package com.example.handbook.streams;

import org.junit.jupiter.api.Test;
import java.util.List;
import static org.junit.jupiter.api.Assertions.*;

class OrderAnalyticsPipelineTest {
    @Test
    void computesRegionStatsAndTopSku() {
        var orders = List.of(
            new OrderAnalyticsPipeline.Order("1", "IN", List.of(new OrderAnalyticsPipeline.Item("A", 3, 100))),
            new OrderAnalyticsPipeline.Order("2", "IN", List.of(new OrderAnalyticsPipeline.Item("B", 1, 500)))
        );
        var pipeline = new OrderAnalyticsPipeline();
        var stats = pipeline.aggregateByRegion(orders).get("IN");
        assertEquals(2L, stats.orderCount());
        assertEquals(800L, stats.totalRevenueCents());
        assertEquals("A", pipeline.topSku(orders).orElseThrow());
    }
}
