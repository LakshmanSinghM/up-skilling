package com.example.handbook.streams;

import java.util.*;
import java.util.stream.Collectors;

public class OrderAnalyticsPipeline {
    public record Item(String sku, int qty, long unitPriceCents) {}
    public record Order(String id, String region, List<Item> items) {}
    public record RegionStats(long orderCount, long totalRevenueCents) {}

    public Map<String, RegionStats> aggregateByRegion(List<Order> orders) {
        return orders.stream().collect(Collectors.groupingBy(
            Order::region,
            Collectors.teeing(
                Collectors.counting(),
                Collectors.summingLong(o -> o.items().stream()
                        .mapToLong(i -> i.qty() * i.unitPriceCents()).sum()),
                RegionStats::new
            )
        ));
    }

    public Optional<String> topSku(List<Order> orders) {
        return orders.stream()
                .flatMap(o -> o.items().stream())
                .collect(Collectors.groupingBy(Item::sku, Collectors.summingInt(Item::qty)))
                .entrySet().stream()
                .max(Map.Entry.comparingByValue())
                .map(Map.Entry::getKey);
    }
}
