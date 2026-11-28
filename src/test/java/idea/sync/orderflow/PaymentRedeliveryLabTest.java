package idea.sync.orderflow;

import io.camunda.client.CamundaClient;
import io.camunda.client.api.command.ClientHttpException;
import io.camunda.client.api.response.ActivatedJob;
import io.camunda.client.api.response.Process;
import io.camunda.client.api.search.enums.ElementInstanceState;
import io.camunda.client.api.search.enums.MessageSubscriptionState;
import io.camunda.client.api.worker.JobClient;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.EnabledIfSystemProperty;

import java.io.IOException;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.concurrent.atomic.AtomicReference;

import static org.awaitility.Awaitility.await;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class PaymentRedeliveryLabTest {

    private static final String SENDER_ID = "Rel002_Payment_ConfirmOrder";
    private static final String RECEIVER_ID = "Rel002_OrderFlow_AwaitPaymentConfirmation";
    private static final Duration ACTIVATION_TIMEOUT = Duration.ofSeconds(8);
    private static final Duration RECEIPT_RETRY_BACKOFF = Duration.ofSeconds(2);
    private static final Duration WAIT_FOR_RESULT = Duration.ofSeconds(25);

    @Test
    @EnabledIfSystemProperty(named = "orderflow.runRedeliveryLab", matches = "true")
    void reactivatesTheSameJobAfterCorrelationWithoutCompletion() throws Exception {
        String runId = UUID.randomUUID().toString();
        String jobType = "rel-002-payment-" + runId;

        try (CamundaClient client = connect()) {
            List<Process> processes = deployFixture(client, jobType);
            long receiverKey = start(client, processes, RECEIVER_ID, Map.of("orderId", runId));
            awaitSubscription(client, receiverKey, runId);

            long senderKey = start(client, processes, SENDER_ID, Map.of("orderId", runId));
            try {
                var handler = new PaymentConfirmationWorker(client);
                AttemptAction attempt = (jobClient, job) -> runOriginalWorker(handler, job);
                Attempt first = handleOnce(client, jobType, "rel-002-first", attempt);
                assertEquals(senderKey, first.senderKey());
                assertEquals(200, first.correlationStatus());
                assertEquals(Long.toString(receiverKey), first.recipientKey());
                await("order already confirmed").atMost(WAIT_FOR_RESULT).until(() ->
                        hasElement(client, receiverKey, "Event_OrderPaymentConfirmed", ElementInstanceState.COMPLETED));
                await("sender still at the throw event").atMost(WAIT_FOR_RESULT).until(() ->
                        hasElement(client, senderKey, "Event_ThrowPaymentConfirmed", ElementInstanceState.ACTIVE));

                Attempt second = handleOnce(client, jobType, "rel-002-second", attempt);
                assertEquals(senderKey, second.senderKey());
                assertEquals(first.jobKey(), second.jobKey());
                assertFalse(second.receivedAt().isBefore(first.deadline()));
                assertEquals(3, first.retries());
                assertEquals(first.retries(), second.retries());
                assertEquals(404, second.correlationStatus());

                System.out.printf(
                        "REL-002: sender=%d receiver=%d job=%d retries=%d->%d correlation=%d->%d%n",
                        senderKey, receiverKey, first.jobKey(), first.retries(), second.retries(),
                        first.correlationStatus(), second.correlationStatus());
            } finally {
                client.newCancelInstanceCommand(senderKey).send().join();
            }
        }
    }

    @Test
    @EnabledIfSystemProperty(named = "orderflow.runReceiptRecoveryLab", matches = "true")
    void completesRedeliveredJobOnlyForAMatchingPaymentReceipt() throws Exception {
        String orderId = "rel-004-" + UUID.randomUUID();
        String jobType = "rel-004-payment-" + UUID.randomUUID();
        var event = new PaymentReceipt(orderId, UUID.randomUUID().toString());

        try (CamundaClient client = connect()) {
            List<Process> processes = deployFixture(client, jobType);
            long receiverKey = start(client, processes, RECEIVER_ID, Map.of("orderId", orderId));
            awaitSubscription(client, receiverKey, orderId);
            long senderKey = startSender(client, processes, event, receiverKey);

            Attempt first = handleOnce(client, jobType, "rel-004-first", (jobClient, job) -> {
                var accepted = readEvent(job).correlate(client);
                assertEquals(receiverKey, accepted.getProcessInstanceKey().longValue());
                return new Delivery(200, accepted.getProcessInstanceKey().toString(), false);
            });
            assertEquals(senderKey, first.senderKey());
            await("receiver completed").atMost(WAIT_FOR_RESULT).until(() ->
                    hasElement(client, receiverKey, "Event_OrderPaymentConfirmed", ElementInstanceState.COMPLETED));
            await("sender still at the throw event").atMost(WAIT_FOR_RESULT).until(() ->
                    hasElement(client, senderKey, "Event_ThrowPaymentConfirmed", ElementInstanceState.ACTIVE));
            await("original receipt visible").atMost(WAIT_FOR_RESULT).until(() ->
                    PaymentReceipt.read(client, receiverKey).filter(event::equals).isPresent());

            AttemptAction recover = (jobClient, job) ->
                    recoverFromReceipt(client, jobClient, job, key -> PaymentReceipt.read(client, key));
            Attempt second = handleOnce(client, jobType, "rel-004-recovery", recover);
            assertEquals(senderKey, second.senderKey());
            assertEquals(first.jobKey(), second.jobKey());
            assertEquals(first.retries(), second.retries());
            assertFalse(second.receivedAt().isBefore(first.deadline()));
            assertEquals(404, second.correlationStatus());
            assertTrue(second.completed());
            assertEquals(Long.toString(receiverKey), second.recipientKey());
            await("original sender completed").atMost(WAIT_FOR_RESULT).until(() ->
                    hasElement(client, senderKey, "Event_PaymentConfirmationSent", ElementInstanceState.COMPLETED));
            assertEquals(1, client.newCorrelatedMessageSubscriptionSearchRequest().filter(filter -> filter
                            .processInstanceKey(receiverKey)
                            .messageName(PaymentReceipt.MESSAGE_NAME)
                            .correlationKey(orderId))
                    .send().join().items().size());

            var distinctEvent = new PaymentReceipt(orderId, UUID.randomUUID().toString());
            long distinctSenderKey = startSender(client, processes, distinctEvent, receiverKey);
            try {
                Attempt distinct = handleOnce(client, jobType, "rel-004-new-event", recover);
                assertEquals(distinctSenderKey, distinct.senderKey());
                assertEquals(404, distinct.correlationStatus());
                assertFalse(distinct.completed());
                await("new event still at the throw event").atMost(WAIT_FOR_RESULT).until(() ->
                        hasElement(client, distinctSenderKey, "Event_ThrowPaymentConfirmed", ElementInstanceState.ACTIVE));
                assertEquals(event, PaymentReceipt.read(client, receiverKey).orElseThrow());
            } finally {
                client.newCancelInstanceCommand(distinctSenderKey).send().join();
            }

            System.out.printf("REL-004: job=%d sender=%d recovered and completed, distinct event left incomplete%n",
                    first.jobKey(), senderKey);
        }
    }

    @Test
    @EnabledIfSystemProperty(named = "orderflow.runDeferredReceiptLab", matches = "true")
    void defersTheSameJobUntilTheReceiptIsVisible() throws Exception {
        String orderId = "rel-005-" + UUID.randomUUID();
        String jobType = "rel-005-payment-" + UUID.randomUUID();
        var event = new PaymentReceipt(orderId, UUID.randomUUID().toString());

        try (CamundaClient client = connect()) {
            List<Process> processes = deployFixture(client, jobType);
            long receiverKey = start(client, processes, RECEIVER_ID, Map.of("orderId", orderId));
            awaitSubscription(client, receiverKey, orderId);
            assertEquals(receiverKey, event.correlate(client).getProcessInstanceKey().longValue());
            await("receiver completed").atMost(WAIT_FOR_RESULT).until(() ->
                    hasElement(client, receiverKey, "Event_OrderPaymentConfirmed", ElementInstanceState.COMPLETED));
            // Make the second lookup deterministic without delaying the worker after Fail Job.
            await("original receipt visible").atMost(WAIT_FOR_RESULT).until(() ->
                    PaymentReceipt.read(client, receiverKey).filter(event::equals).isPresent());
            long senderKey = startSender(client, processes, event, receiverKey);
            await("sender at the throw event").atMost(WAIT_FOR_RESULT).until(() ->
                    hasElement(client, senderKey, "Event_ThrowPaymentConfirmed", ElementInstanceState.ACTIVE));

            var firstReadAt = new AtomicReference<Instant>();
            Attempt first = handleOnce(client, jobType, "rel-005-receipt-not-visible",
                    (jobClient, job) -> recoverFromReceipt(client, jobClient, job, key -> {
                        assertEquals(receiverKey, key);
                        firstReadAt.set(Instant.now());
                        return Optional.empty();
                    }));
            assertEquals(senderKey, first.senderKey());
            assertEquals(404, first.correlationStatus());
            assertFalse(first.completed());
            Attempt second = handleOnce(client, jobType, "rel-005-receipt-visible",
                    (jobClient, job) -> recoverFromReceipt(client, jobClient, job, key -> PaymentReceipt.read(client, key)));
            assertEquals(senderKey, second.senderKey());
            assertEquals(first.jobKey(), second.jobKey());
            assertFalse(second.receivedAt().isBefore(firstReadAt.get().plus(RECEIPT_RETRY_BACKOFF)),
                    "Job reactivated before the retry backoff elapsed");
            assertEquals(3, first.retries());
            assertEquals(2, second.retries());
            assertEquals(404, second.correlationStatus());
            assertTrue(second.completed());
            assertEquals(Long.toString(receiverKey), second.recipientKey());
            await("sender completed on the second activation").atMost(WAIT_FOR_RESULT).until(() ->
                    hasElement(client, senderKey, "Event_PaymentConfirmationSent", ElementInstanceState.COMPLETED));

            System.out.printf("REL-005: job=%d retries=%d->%d backoff observed=%d ms, sender completed%n",
                    first.jobKey(), first.retries(), second.retries(),
                    Duration.between(firstReadAt.get(), second.receivedAt()).toMillis());
        }
    }

    private static Delivery recoverFromReceipt(CamundaClient client, JobClient jobClient, ActivatedJob job,
                                               ReceiptLookup lookup) throws IOException {
        var event = readEvent(job);
        long expectedReceiverKey = Long.parseLong((String) job.getVariablesAsMap().get("expectedReceiverKey"));
        var rejected = assertThrows(ClientHttpException.class, () -> event.correlate(client));
        assertEquals(404, rejected.code());

        Optional<PaymentReceipt> receipt = lookup.read(expectedReceiverKey);
        if (receipt.isEmpty()) {
            jobClient.newFailCommand(job.getKey())
                    .retries(job.getRetries() - 1)
                    .retryBackoff(RECEIPT_RETRY_BACKOFF)
                    .errorMessage("Payment receipt is not visible for process " + expectedReceiverKey)
                    .send().join();
            return new Delivery(404, null, false);
        }
        if (!receipt.get().equals(event)) {
            return new Delivery(404, null, false);
        }

        String receiverKey = Long.toString(expectedReceiverKey);
        jobClient.newCompleteCommand(job.getKey())
                .variable("matchedProcessInstanceKey", receiverKey)
                .send().join();
        return new Delivery(404, receiverKey, true);
    }

    private static PaymentReceipt readEvent(ActivatedJob job) {
        var variables = job.getVariablesAsMap();
        return new PaymentReceipt((String) variables.get("orderId"), (String) variables.get("paymentEventId"));
    }

    private static Delivery runOriginalWorker(PaymentConfirmationWorker handler, ActivatedJob job) {
        try {
            String orderId = (String) job.getVariablesAsMap().get("orderId");
            String key = handler.confirmPayment(orderId).get("matchedProcessInstanceKey");
            return new Delivery(200, key, false);
        } catch (ClientHttpException failure) {
            return new Delivery(failure.code(), null, false);
        }
    }

    private static Attempt handleOnce(CamundaClient client, String jobType, String workerName, AttemptAction action)
            throws Exception {
        var outcome = new CompletableFuture<Attempt>();
        try (var worker = client.newWorker().jobType(jobType)
                .handler((jobClient, job) -> {
                    Instant receivedAt = Instant.now();
                    Instant deadline = Instant.ofEpochMilli(job.getDeadline());
                    try {
                        Delivery delivery = action.handle(jobClient, job);
                        outcome.complete(new Attempt(job.getKey(), job.getProcessInstanceKey(),
                                job.getRetries(), receivedAt, deadline, delivery.correlationStatus(),
                                delivery.recipientKey(), delivery.completed()));
                    } catch (Exception | AssertionError failure) {
                        outcome.completeExceptionally(failure);
                    }
                })
                .name(workerName)
                .timeout(ACTIVATION_TIMEOUT)
                .maxJobsActive(1)
                .pollInterval(Duration.ofMillis(250))
                .streamEnabled(false)
                .fetchVariables("orderId", "paymentEventId", "expectedReceiverKey")
                .open()) {
            return outcome.get(WAIT_FOR_RESULT.toSeconds(), TimeUnit.SECONDS);
        }
    }

    private static List<Process> deployFixture(CamundaClient client, String jobType) throws IOException {
        try (var input = PaymentRedeliveryLabTest.class
                .getResourceAsStream("/bpmn/orderflow-payment-correlation.bpmn")) {
            if (input == null) {
                throw new IOException("Payment correlation model is missing from the classpath");
            }
            String fixture = new String(input.readAllBytes(), StandardCharsets.UTF_8)
                    .replace("Payment_ConfirmOrder", SENDER_ID)
                    .replace("OrderFlow_AwaitPaymentConfirmation", RECEIVER_ID)
                    .replace("orderflow-send-payment-confirmed", jobType);
            return client.newDeployResourceCommand().addResourceStringUtf8(fixture, "rel-002-payment.bpmn")
                    .send().join().getProcesses();
        }
    }

    private static long startSender(CamundaClient client, List<Process> processes, PaymentReceipt event,
                                    long receiverKey) {
        return start(client, processes, SENDER_ID, Map.of(
                "orderId", event.orderId(),
                "paymentEventId", event.paymentEventId(),
                "expectedReceiverKey", Long.toString(receiverKey)));
    }

    private static long start(CamundaClient client, List<Process> processes, String processId,
                              Map<String, Object> variables) {
        long definitionKey = processes.stream().filter(process -> process.getBpmnProcessId().equals(processId))
                .findFirst().orElseThrow().getProcessDefinitionKey();
        return client.newCreateInstanceCommand().processDefinitionKey(definitionKey)
                .variables(variables)
                .send().join().getProcessInstanceKey();
    }

    private static boolean hasElement(CamundaClient client, long processKey, String elementId,
                                      ElementInstanceState state) {
        return !client.newElementInstanceSearchRequest().filter(filter -> filter
                        .processInstanceKey(processKey).elementId(elementId).state(state))
                .send().join().items().isEmpty();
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

    private static void awaitSubscription(CamundaClient client, long receiverKey, String orderId) {
        await("open payment subscription").atMost(WAIT_FOR_RESULT).until(() ->
                !client.newMessageSubscriptionSearchRequest().filter(filter -> filter
                                .processInstanceKey(receiverKey)
                                .messageName(PaymentReceipt.MESSAGE_NAME)
                                .correlationKey(orderId)
                                .messageSubscriptionState(MessageSubscriptionState.CREATED))
                        .send().join().items().isEmpty());
    }

    @FunctionalInterface
    private interface AttemptAction {
        Delivery handle(JobClient jobClient, ActivatedJob job) throws IOException;
    }

    @FunctionalInterface
    private interface ReceiptLookup {
        Optional<PaymentReceipt> read(long receiverKey) throws IOException;
    }

    private record Delivery(int correlationStatus, String recipientKey, boolean completed) {
    }

    private record Attempt(long jobKey, long senderKey, int retries, Instant receivedAt, Instant deadline,
                           int correlationStatus, String recipientKey, boolean completed) {
    }
}
