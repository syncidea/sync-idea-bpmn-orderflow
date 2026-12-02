package idea.sync.orderflow;

import com.fasterxml.jackson.annotation.JsonCreator;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.fasterxml.jackson.databind.JsonNode;
import io.camunda.client.annotation.JobWorker;
import io.camunda.client.annotation.VariablesAsType;
import org.springframework.stereotype.Component;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Component
public class StockCheckWorker {

    private static final Map<String, Long> AVAILABLE_STOCK = Map.of(
            "BOOK", 3L,
            "CABLE", 1L
    );

    @JobWorker(type = "orderflow-check-stock")
    public Map<String, Boolean> checkStock(@VariablesAsType OrderVariables variables) {
        if (variables.items() == null || variables.items().isEmpty()) {
            throw new IllegalArgumentException("The order must contain at least one item");
        }

        Map<String, Long> requestedBySku = new HashMap<>();
        for (OrderItem item : variables.items()) {
            if (item == null || item.sku() == null || item.sku().isBlank() || item.quantity() <= 0) {
                throw new IllegalArgumentException("Each item must have a SKU and a positive quantity");
            }
            requestedBySku.merge(item.sku(), (long) item.quantity(), Long::sum);
        }

        boolean stockAvailable = requestedBySku.entrySet().stream()
                .allMatch(item -> item.getValue() <= AVAILABLE_STOCK.getOrDefault(item.getKey(), 0L));
        return Map.of("stockAvailable", stockAvailable);
    }

    public record OrderVariables(List<OrderItem> items) {
    }

    public record OrderItem(String sku, int quantity) {

        @JsonCreator
        public static OrderItem fromJson(@JsonProperty("sku") JsonNode sku,
                                         @JsonProperty("quantity") JsonNode quantity) {
            if (sku == null || !sku.isTextual()) {
                throw new IllegalArgumentException("Item SKU must be a JSON string");
            }
            if (quantity == null || !quantity.isIntegralNumber() || !quantity.canConvertToInt()) {
                throw new IllegalArgumentException("Item quantity must be a JSON integer within Java int range");
            }
            return new OrderItem(sku.textValue(), quantity.intValue());
        }
    }
}
