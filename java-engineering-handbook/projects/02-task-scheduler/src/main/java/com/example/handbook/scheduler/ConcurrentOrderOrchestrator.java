package com.example.handbook.scheduler;

import java.util.concurrent.*;

public class ConcurrentOrderOrchestrator implements AutoCloseable {
    public record OrderReceipt(String orderId, boolean inventoryReserved, boolean paymentAuthorized) {}

    private final ExecutorService executor = new ThreadPoolExecutor(
            4, 8, 30, TimeUnit.SECONDS,
            new ArrayBlockingQueue<>(100),
            new ThreadPoolExecutor.CallerRunsPolicy()
    );

    public CompletableFuture<OrderReceipt> processOrderAsync(String orderId) {
        CompletableFuture<Boolean> inventory = CompletableFuture
                .supplyAsync(() -> true, executor)
                .orTimeout(2, TimeUnit.SECONDS);

        CompletableFuture<Boolean> payment = CompletableFuture
                .supplyAsync(() -> true, executor)
                .orTimeout(2, TimeUnit.SECONDS);

        return inventory.thenCombine(payment, (inv, pay) -> new OrderReceipt(orderId, inv, pay));
    }

    @Override
    public void close() {
        executor.shutdown();
        try {
            if (!executor.awaitTermination(5, TimeUnit.SECONDS)) executor.shutdownNow();
        } catch (InterruptedException e) {
            executor.shutdownNow();
            Thread.currentThread().interrupt();
        }
    }
}
