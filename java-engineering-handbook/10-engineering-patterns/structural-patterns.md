# Structural Patterns

## 1. Overview
Structural patterns compose objects cleanly: **Adapter** translates incompatible third-party APIs into domain ports, **Decorator** layers cross-cutting behavior dynamically (caching, metrics, logging) around an interface, **Proxy** intercepts access, and **Composite** treats trees uniformly.

## 2. Why It Matters
Calling Stripe, Razorpay, or AWS SDK classes directly inside business services couples your domain to vendor DTOs. Wrapping vendors behind an **Adapter** keeps domain tests fast and vendor swaps localized.

## 3. Code Implementation
```java
package com.example.patterns;

import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;

public class StructuralPatternsDemo {
    interface RateProvider { double usdTo(String currency); }

    // Adapter: wraps legacy/external SDK behind clean domain interface
    static class LegacyForexAdapter implements RateProvider {
        @Override
        public double usdTo(String currency) { return 83.5; }
    }

    // Decorator: adds thread-safe caching around ANY RateProvider without modifying it
    static class CachingRateProvider implements RateProvider {
        private final RateProvider delegate;
        private final Map<String, Double> cache = new ConcurrentHashMap<>();

        CachingRateProvider(RateProvider delegate) { this.delegate = delegate; }

        @Override
        public double usdTo(String currency) {
            return cache.computeIfAbsent(currency, delegate::usdTo);
        }
    }

    public static void main(String[] args) {
        RateProvider provider = new CachingRateProvider(new LegacyForexAdapter());
        System.out.println("INR rate: " + provider.usdTo("INR"));
    }
}
```

## 4. Engineering Decisions
- Prefer **Decorator** (composition) over deep inheritance hierarchies (`CachedLoggingRetryingRateProvider extends ...`).
- In Spring, use `@Primary` + constructor injection (`public CachingRateProvider(@Qualifier("httpProvider") RateProvider delegate)`) to compose decorators cleanly.
