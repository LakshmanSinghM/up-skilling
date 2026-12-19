# Spring Security Internals

## 1. Overview
Spring Security operates as a Servlet `FilterChain` (`DelegatingFilterProxy` -> `FilterChainProxy` -> `SecurityFilterChain`) executing *before* `DispatcherServlet` and Spring MVC controllers—storing authenticated identity inside a `ThreadLocal`-backed `SecurityContextHolder`.

## 2. Why It Matters
Misplacing custom JWT filters, mutating `SecurityContextHolder` without cleanup, or forgetting stateless session policies (`SessionCreationPolicy.STATELESS`) causes subtle 401/403 bugs and cross-request identity leaks.

## 3. Internal Working
1. Incoming HTTP request hits Tomcat -> Servlet Filter chain -> `FilterChainProxy` selects matching `SecurityFilterChain`.
2. Filters run sequentially (`SecurityContextHolderFilter` -> `CorsFilter` -> custom `JwtAuthFilter` -> `AuthorizationFilter`).
3. `JwtAuthFilter` verifies signature & expiry, builds `UsernamePasswordAuthenticationToken`, sets `SecurityContextHolder.getContext().setAuthentication(auth)`, and passes to `chain.doFilter(req, res)`.
4. `SecurityContextHolderFilter` clears `SecurityContextHolder` in a `finally` block on return so pooled Tomcat threads never leak auth state!
5. Method security (`@EnableMethodSecurity` -> `@PreAuthorize("hasRole('ADMIN')")`) wraps beans with AOP interceptors checking `SecurityContextHolder`.

## 4. Code Implementation
```java
package com.example.spring;

import org.springframework.context.annotation.*;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
@EnableMethodSecurity
public class SecurityConfig {

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        return http
            // Stateless JWT REST APIs disable CSRF; browser cookie sessions MUST keep CSRF enabled!
            .csrf(csrf -> csrf.disable())
            .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/actuator/health/**", "/api/v1/auth/**").permitAll()
                .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                .anyRequest().authenticated()
            )
            // .addFilterBefore(jwtFilter, UsernamePasswordAuthenticationFilter.class)
            .build();
    }
}
```

## 5. Engineering Decisions
- **Disable CSRF *only* for token-based (`Authorization: Bearer ...`) stateless APIs**; never disable CSRF when using session or auth cookies!
- **Pass `DelegatingSecurityContextAsyncTaskExecutor`** (or Spring Security's `TaskDecorator`) if `@Async` methods access `SecurityContextHolder.getContext()`.

## 6. Common Problems
- Registering a custom `OncePerRequestFilter` as a `@Component` *and* adding it to `HttpSecurity`: Spring Boot auto-registers every `@Component Filter` in the root Servlet filter chain *outside* Spring Security too—running your JWT filter **twice**! Either don't annotate it `@Component` (construct in config) or register `FilterRegistrationBean.setEnabled(false)`.
- Confusing `hasRole("ADMIN")` (automatically prepends `"ROLE_"`, checking `"ROLE_ADMIN"`) with `hasAuthority("ADMIN")`.

## 7. Production Perspective
- Enforce fine-grained ownership checks (`@PreAuthorize("#userId == authentication.principal.id or hasRole('ADMIN')")`) at the service layer to stop IDOR (Insecure Direct Object Reference) vulnerabilities.

## 8. Related Topics
- [Module 04 — Concurrency Patterns](../04-concurrency/concurrency-patterns.md) (`ThreadLocal`)
- [Module 08 — Security Fundamentals](../08-production-java/security-fundamentals.md)
