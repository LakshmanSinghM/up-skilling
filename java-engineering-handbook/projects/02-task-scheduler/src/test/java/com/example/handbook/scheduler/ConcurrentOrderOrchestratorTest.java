package com.example.handbook.scheduler;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class ConcurrentOrderOrchestratorTest {
    @Test
    void processesOrderConcurrently() {
        try (var orchestrator = new ConcurrentOrderOrchestrator()) {
            var receipt = orchestrator.processOrderAsync("ORD-101").join();
            assertTrue(receipt.inventoryReserved());
            assertTrue(receipt.paymentAuthorized());
        }
    }
}
