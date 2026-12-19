package com.example.handbook.prod;

import org.junit.jupiter.api.Test;
import java.util.concurrent.atomic.AtomicInteger;
import static org.junit.jupiter.api.Assertions.*;

class ResilientGatewayClientTest {
    @Test
    void retriesTransientFailureAndSucceeds() throws Exception {
        AtomicInteger attempts = new AtomicInteger(0);
        try (var client = new ResilientGatewayClient(4)) {
            String result = client.executeWithRetryAsync(() -> {
                if (attempts.incrementAndGet() < 3) throw new IllegalStateException("transient");
                return "OK";
            }, 3).get();
            assertEquals("OK", result);
            assertEquals(1L, client.getSuccessCount());
        }
    }
}
