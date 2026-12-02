package idea.sync.orderflow;

import io.camunda.client.CamundaClient;
import io.camunda.client.api.command.ClientHttpException;
import io.camunda.client.api.response.CorrelateMessageResponse;
import io.camunda.client.api.search.enums.ElementInstanceState;
import io.camunda.client.api.search.enums.MessageSubscriptionState;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

import java.io.IOException;
import java.net.URI;
import java.time.Duration;
import java.util.UUID;

import static org.awaitility.Awaitility.await;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

@EnabledIfSystemProperty(named = "orderflow.runReceiptLab", matches = "true")
class PaymentReceiptLabTest {

    private static final Duration HISTORY_TIMEOUT = Duration.ofSeconds(20);

    @Test
    void recoversTheSameEventFromTheReceiverAndDistinguishesANewEvent() throws IOException {
        String orderId = "rel-003-" + UUID.randomUUID();
        var original = new PaymentReceipt(orderId, UUID.randomUUID().toString());
        long receiverKey;

        try (CamundaClient sender = connect()) {
            receiverKey = startReceiver(sender, orderId);
            await("open payment subscription").atMost(HISTORY_TIMEOUT).until(() ->
                    !sender.newMessageSubscriptionSearchRequest().filter(filter -> filter
                                    .processInstanceKey(receiverKey)
                                    .messageName(PaymentReceipt.MESSAGE_NAME)
                                    .correlationKey(orderId)
                                    .messageSubscriptionState(MessageSubscriptionState.CREATED))
                            .send().join().items().isEmpty());
            assertTrue(PaymentReceipt.read(sender, receiverKey).isEmpty());

            CorrelateMessageResponse accepted = original.correlate(sender);
            assertEquals(receiverKey, accepted.getProcessInstanceKey().longValue());
            await("receiver completed").atMost(HISTORY_TIMEOUT).until(() ->
                    !sender.newElementInstanceSearchRequest().filter(filter -> filter
                                    .processInstanceKey(receiverKey)
                                    .elementId("Event_OrderPaymentConfirmed")
                                    .state(ElementInstanceState.COMPLETED))
                            .send().join().items().isEmpty());
        }

        try (CamundaClient restartedSender = connect()) {
            assertNotFound(restartedSender, original);
            PaymentReceipt recovered = await("receiver's payment receipt").atMost(HISTORY_TIMEOUT)
                    .until(() -> PaymentReceipt.read(restartedSender, receiverKey).orElse(null), original::equals);
            assertEquals(original, recovered);

            var separateEvent = new PaymentReceipt(orderId, UUID.randomUUID().toString());
            assertNotFound(restartedSender, separateEvent);
            PaymentReceipt currentReceipt = PaymentReceipt.read(restartedSender, receiverKey).orElseThrow();
            assertEquals(original, currentReceipt);
            assertNotEquals(separateEvent, currentReceipt);

            System.out.printf("REL-003: receiver=%d same event recovered, new event unconfirmed%n", receiverKey);
        }
    }

    private static CamundaClient connect() {
        return CamundaClient.newClientBuilder()
                .applyEnvironmentVariableOverrides(false)
                .restAddress(URI.create("http://127.0.0.1:8080"))
                .grpcAddress(URI.create("http://127.0.0.1:26500"))
                .preferRestOverGrpc(true)
                .defaultRequestTimeout(Duration.ofSeconds(5))
                .build();
    }

    private static long startReceiver(CamundaClient client, String orderId) {
        var deployment = client.newDeployResourceCommand()
                .addResourceFromClasspath("bpmn/orderflow-payment-correlation.bpmn")
                .send().join();
        long definitionKey = deployment.getProcesses().stream()
                .filter(process -> process.getBpmnProcessId().equals("OrderFlow_AwaitPaymentConfirmation"))
                .findFirst().orElseThrow().getProcessDefinitionKey();
        return client.newCreateInstanceCommand().processDefinitionKey(definitionKey)
                .variable("orderId", orderId)
                .send().join().getProcessInstanceKey();
    }

    private static void assertNotFound(CamundaClient sender, PaymentReceipt event) {
        var response = assertThrows(ClientHttpException.class, () -> event.correlate(sender));
        assertEquals(404, response.code());
    }
}
