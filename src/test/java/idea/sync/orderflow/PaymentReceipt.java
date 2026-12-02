package idea.sync.orderflow;

import com.fasterxml.jackson.databind.ObjectMapper;
import io.camunda.client.CamundaClient;
import io.camunda.client.api.response.CorrelateMessageResponse;

import java.io.IOException;
import java.util.Optional;

record PaymentReceipt(String orderId, String paymentEventId) {

    static final String MESSAGE_NAME = "PaymentConfirmed";
    private static final String VARIABLE_NAME = "paymentReceipt";
    private static final ObjectMapper JSON = new ObjectMapper();

    CorrelateMessageResponse correlate(CamundaClient client) {
        return client.newCorrelateMessageCommand()
                .messageName(MESSAGE_NAME)
                .correlationKey(orderId)
                .variable("paymentConfirmed", true)
                .variable(VARIABLE_NAME, this)
                .send().join();
    }

    static Optional<PaymentReceipt> read(CamundaClient client, long receiverKey) throws IOException {
        var records = client.newVariableSearchRequest().filter(filter -> filter
                        .processInstanceKey(receiverKey).scopeKey(receiverKey).name(VARIABLE_NAME))
                .send().join().items();

        if (records.isEmpty()) {
            return Optional.empty();
        }
        if (records.size() != 1) {
            throw new IOException("Ambiguous payment receipt in process " + receiverKey);
        }
        return Optional.of(JSON.readValue(records.getFirst().getValue(), PaymentReceipt.class));
    }
}
