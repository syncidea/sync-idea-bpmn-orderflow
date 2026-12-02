package idea.sync.orderflow;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.exc.ValueInstantiationException;
import idea.sync.orderflow.StockCheckWorker.OrderItem;
import idea.sync.orderflow.StockCheckWorker.OrderVariables;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.ValueSource;

import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class StockCheckWorkerTest {

    private final StockCheckWorker worker = new StockCheckWorker();

    @Test
    void approvesTheOrderWhenEveryItemIsInStock() {
        var order = new OrderVariables(List.of(new OrderItem("BOOK", 3), new OrderItem("CABLE", 1)));

        assertEquals(Map.of("stockAvailable", true), worker.checkStock(order));
    }

    @Test
    void addsQuantitiesForRepeatedSkusBeforeComparingStock() {
        var order = new OrderVariables(List.of(new OrderItem("BOOK", 2), new OrderItem("BOOK", 2)));

        assertEquals(Map.of("stockAvailable", false), worker.checkStock(order));
    }

    @Test
    void treatsAnUnknownSkuAsOutOfStock() {
        var order = new OrderVariables(List.of(new OrderItem("UNKNOWN", 1)));

        assertEquals(Map.of("stockAvailable", false), worker.checkStock(order));
    }

    @Test
    void rejectsAnEmptyOrder() {
        assertThrows(IllegalArgumentException.class, () -> worker.checkStock(new OrderVariables(List.of())));
    }

    @Test
    void rejectsAnInvalidOrderItem() {
        var order = new OrderVariables(List.of(new OrderItem("BOOK", 0)));

        assertThrows(IllegalArgumentException.class, () -> worker.checkStock(order));
    }

    @ParameterizedTest
    @ValueSource(strings = {
            "{\"sku\":\"BOOK\",\"quantity\":3.5}",
            "{\"sku\":\"BOOK\",\"quantity\":\"2\"}",
            "{\"sku\":\"BOOK\",\"quantity\":2147483648}",
            "{\"sku\":\"BOOK\"}",
            "{\"sku\":42,\"quantity\":2}"
    })
    void rejectsItemValuesThatWouldRequireJsonCoercion(String json) {
        var mapper = new ObjectMapper();

        assertThrows(ValueInstantiationException.class, () -> mapper.readValue(json, OrderItem.class));
    }
}
