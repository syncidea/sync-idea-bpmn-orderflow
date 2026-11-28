package idea.sync.orderflow;

import io.camunda.client.CamundaClient;
import io.camunda.client.annotation.JobWorker;
import io.camunda.client.annotation.Variable;
import org.springframework.stereotype.Component;

import java.time.Duration;
import java.util.Map;

@Component
public class PaymentConfirmationWorker {

    private final CamundaClient camundaClient;

    public PaymentConfirmationWorker(CamundaClient camundaClient) {
        this.camundaClient = camundaClient;
    }

    @JobWorker(type = "orderflow-send-payment-confirmed")
    public Map<String, String> confirmPayment(@Variable(name = "orderId") String orderId) {
        if (orderId == null || orderId.isBlank()) {
            throw new IllegalArgumentException("A non-empty orderId is required");
        }

        var correlation = camundaClient.newCorrelateMessageCommand()
                .messageName("PaymentConfirmed")
                .correlationKey(orderId)
                .variable("paymentConfirmed", true)
                .requestTimeout(Duration.ofSeconds(5))
                .send()
                .join();

        return Map.of("matchedProcessInstanceKey", correlation.getProcessInstanceKey().toString());
    }
}
