package com.example.handbook.jvm;

import java.lang.annotation.*;
import java.lang.management.*;
import java.lang.reflect.Method;
import java.util.*;

public class JvmRuntimeInspector {

    @Retention(RetentionPolicy.RUNTIME)
    @Target(ElementType.METHOD)
    public @interface BenchTarget {
        String label();
    }

    public record RuntimeSnapshot(long heapUsedMb, long heapMaxMb, int threadCount, List<String> gcNames) {}

    public RuntimeSnapshot captureSnapshot() {
        MemoryUsage heap = ManagementFactory.getMemoryMXBean().getHeapMemoryUsage();
        int threads = ManagementFactory.getThreadMXBean().getThreadCount();
        List<String> gcs = ManagementFactory.getGarbageCollectorMXBeans().stream()
                .map(GarbageCollectorMXBean::getName)
                .toList();
        return new RuntimeSnapshot(
                heap.getUsed() / (1024 * 1024),
                heap.getMax() / (1024 * 1024),
                threads,
                gcs
        );
    }

    public List<String> findAnnotatedMethods(Class<?> target) {
        List<String> names = new ArrayList<>();
        for (Method m : target.getDeclaredMethods()) {
            if (m.isAnnotationPresent(BenchTarget.class)) {
                names.add(m.getAnnotation(BenchTarget.class).label() + ":" + m.getName());
            }
        }
        return names;
    }
}
