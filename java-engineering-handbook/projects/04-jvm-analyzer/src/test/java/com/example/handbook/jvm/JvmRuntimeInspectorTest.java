package com.example.handbook.jvm;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.*;

class JvmRuntimeInspectorTest {
    static class SampleBean {
        @JvmRuntimeInspector.BenchTarget(label = "fast")
        public void run() {}
    }

    @Test
    void inspectsHeapAndAnnotations() {
        var inspector = new JvmRuntimeInspector();
        var snap = inspector.captureSnapshot();
        assertTrue(snap.threadCount() > 0);
        assertFalse(snap.gcNames().isEmpty());
        assertEquals(java.util.List.of("fast:run"), inspector.findAnnotatedMethods(SampleBean.class));
    }
}
