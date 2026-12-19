# Behavioral Patterns

## 1. Overview
Behavioral patterns organize algorithms and control flow: **Strategy** swaps algorithms dynamically, **Chain of Responsibility** builds sequential validation/processing pipelines, **Observer** decouples event producers from consumers, **Template Method** fixes an algorithm skeleton, and **Command** encapsulates actions.

## 2. Why It Matters
Replacing 400-line `if (type.equals("UPI")) ... else if (type.equals("CARD")) ...` blocks with a Spring-injected **Strategy Map** (`Map<PaymentType, PaymentStrategy>`) satisfies Open/Closed cleanly without modifying existing payment handlers when adding Apple Pay.

## 3. Code Implementation
```java
package com.example.patterns;

import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

public class BehavioralPatternsDemo {
    enum PaymentMethod { CARD, UPI }
    interface PaymentStrategy {
        PaymentMethod supports();
        String pay(long cents);
    }

    static class CardStrategy implements PaymentStrategy {
        public PaymentMethod supports() { return PaymentMethod.CARD; }
        public String pay(long cents) { return "Charged card: " + cents; }
    }

    static class UpiStrategy implements PaymentStrategy {
        public PaymentMethod supports() { return PaymentMethod.UPI; }
        public String pay(long cents) { return "Debited UPI: " + cents; }
    }

    static class PaymentRouter {
        private final Map<PaymentMethod, PaymentStrategy> strategies;

        // In Spring Boot, inject List<PaymentStrategy> directly and index into an EnumMap!
        PaymentRouter(List<PaymentStrategy> list) {
            this.strategies = list.stream().collect(
                Collectors.toMap(PaymentStrategy::supports, Function.identity(),
                    (a, b) -> a, () -> new EnumMap<>(PaymentMethod.class))
            );
        }

        String execute(PaymentMethod method, long cents) {
            PaymentStrategy s = strategies.get(method);
            if (s == null) throw new IllegalArgumentException("Unsupported: " + method);
            return s.pay(cents);
        }
    }

    public static void main(String[] args) {
        var router = new PaymentRouter(List.of(new CardStrategy(), new UpiStrategy()));
        System.out.println(router.execute(PaymentMethod.UPI, 5000));
    }
}
```

## 4. Engineering Decisions
- Use **Spring `List<StrategyInterface>` injection + `EnumMap`** for pluggable domain handlers.
- Use **Chain of Responsibility** (`List<OrderValidator>`) when multiple ordered checks or filters run sequentially (Servlet Filters, validation pipelines).
