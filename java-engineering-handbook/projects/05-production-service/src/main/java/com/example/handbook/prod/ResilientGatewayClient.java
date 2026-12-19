package com.example.handbook.prod;

import java.util.concurrent.*;
import java.util.concurrent.atomic.LongAdder;
import java.util.function.Supplier;

public class ResilientGatewayClient implements AutoCloseable {
    private final ExecutorService vtExecutor = Executors.newVirtualThreadPerTaskExecutor();
    private final Semaphore bulkhead;
    private final LongAdder successCount = new LongAdder();

    public ResilientGatewayClient(int maxConcurrent) {
        this.bulkhead = new Semaphore(maxConcurrent);
    }

    public Future<String> executeWithRetryAsync(Supplier<String> remoteCall, int maxAttempts) {
        return vtExecutor.submit(() -> {
            bulkhead.acquire();
            try {
                RuntimeException lastError = null;
                for (int attempt = 1; attempt <= maxAttempts; attempt++) {
                    try {
                        String res = remoteCall.get();
                        successCount.increment();
                        return res;
                    } catch (RuntimeException ex) {
                        lastError = ex;
                        if (attempt < maxAttempts) {
                            Thread.sleep(20L * (1L << (attempt - 1)));
                        }
                    }
                }
                throw lastError;
            } finally {
                bulkhead.release();
            }
        });
    }

    public long getSuccessCount() { return successCount.sum(); }

    @Override
    public void close() {
        vtExecutor.shutdown();
        try {
            if (!vtExecutor.awaitTermination(5, TimeUnit.SECONDS)) vtExecutor.shutdownNow();
        } catch (InterruptedException e) {
            vtExecutor.shutdownNow();
            Thread.currentThread().interrupt();
        }
    }
}
