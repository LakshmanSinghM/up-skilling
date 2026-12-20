# 03. AWS WAF, Shield & Amazon Cognito (Edge & App Security)

## 1. The Problem
Even with clean Spring Boot code and least-privilege IAM roles, public REST endpoints face volumetric DDoS floods, automated credential-stuffing bots hitting `/api/v1/auth/login`, SQL injection scanners, and the burden of building user signup/MFA/password-reset/OAuth2 flows from scratch.

---

## 2. Edge Defense: AWS WAF & AWS Shield

| Service | Layer & Role | Cost | When to Use |
|---|---|---|---|
| **AWS Shield Standard** | Automatic L3/L4 SYN/UDP flood DDoS protection on CloudFront, Route 53, ALB | **Free** (always on) | Every production workload |
| **AWS Shield Advanced** | 24/7 DRT support, DDoS cost-spike protection, advanced L7 mitigation | **`$3,000/month`** (1-yr commit) | High-profile enterprise/fintech targets |
| **AWS WAF** | L7 HTTP firewall attached to **CloudFront**, **ALB**, or **API Gateway** | `~$5/WebACL` + `$1/rule` + `$0.60/1M reqs` | **All public-facing production APIs** |

### Essential WAF Rule Stack for Spring Boot APIs
1. **`AWSManagedRulesCommonRuleSet`:** Blocks common OWASP Top-10 payloads (XSS, path traversal).
2. **`AWSManagedRulesSQLiRuleSet`:** Stops automated SQLi scanners before they even wake Tomcat threads.
3. **`AWSManagedRulesAmazonIpReputationList`:** Drops known botnet/tor exit IPs.
4. **Rate-Based Rules:** Block any source IP exceeding e.g. `1,000 requests / 5 min` globally, and a tight **`20 requests / 5 min`** specifically on `POST /api/v1/auth/login`!

> **Failure Scenario — WAF False Positives:** `CommonRuleSet` (`SizeRestrictions_BODY` or `CrossSiteScripting_BODY`) blocks legitimate rich-text JSON or file uploads > 8 KB with `403 Forbidden`! Always deploy new WAF rules in **`Count` mode** for 48 hours first while inspecting CloudWatch WAF logs before flipping to `Block`.

---

## 3. Authentication: Amazon Cognito vs Custom Spring Security JWT

### When to Use Amazon Cognito
- You want managed **User Pools** (signup, email/SMS OTP, MFA, password reset, social IdPs like Google/Apple Sign-In) with zero auth database tables or security-patching burden.
- Issues standard **OIDC / JWT RS256** access & ID tokens verifiable by Spring Security (`OAuth2 Resource Server`) with zero calls back to Cognito per API request!

### When NOT to Use Cognito (Build Custom Auth or Use Auth0/Keycloak)
- Complex B2B multi-tenant enterprise SSO (SAML/SCIM per-customer custom claims) or ultra-custom token revocation/session workflows where Cognito's rigid Lambda triggers and `35-attribute` limits feel restrictive.

### Spring Boot 3 Integration (`spring-boot-starter-oauth2-resource-server`)
Spring Boot verifies Cognito's RS256 JWT signature locally using Cognito's cached **JWKS public keys**—stateless, `< 1 ms`, and zero secret sharing:

```yaml
# application-prod.yml
spring:
  security:
    oauth2:
      resourceserver:
        jwt:
          # Spring auto-fetches JWKS from <issuer-uri>/.well-known/jwks.json & caches keys!
          issuer-uri: https://cognito-idp.ap-south-1.amazonaws.com/ap-south-1_XXXXXXXXX
```

```java
package com.example.aws.security;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.server.resource.authentication.JwtGrantedAuthoritiesConverter;
import org.springframework.security.web.SecurityFilterChain;

@Configuration
@EnableMethodSecurity
public class CognitoResourceServerConfig {

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        return http
            .csrf(csrf -> csrf.disable())
            .sessionManagement(sm -> sm.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers("/actuator/health/**").permitAll()
                .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                .anyRequest().authenticated()
            )
            .oauth2ResourceServer(oauth2 -> oauth2
                .jwt(jwt -> jwt.jwtAuthenticationConverter(cognitoGroupsConverter()))
            )
            .build();
    }

    // Maps Cognito's "cognito:groups" JWT claim -> Spring Security ROLE_* authorities
    @Bean
    public JwtAuthenticationConverter cognitoGroupsConverter() {
        JwtGrantedAuthoritiesConverter grantedAuthorities = new JwtGrantedAuthoritiesConverter();
        grantedAuthorities.setAuthoritiesClaimName("cognito:groups");
        grantedAuthorities.setAuthorityPrefix("ROLE_");

        JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(grantedAuthorities);
        return converter;
    }
}
```

---

## 4. Production Request Security Flow

```mermaid
flowchart LR
    Client["Mobile / React App"] -->|"1. Login -> JWT"| Cognito["Amazon Cognito"]
    Client -->|"2. HTTPS + Bearer JWT"| WAF["AWS WAF + Shield\n(Rate Limit + SQLi Filter)"]
    WAF --> ALB["ALB (ACM TLS 1.3)"]
    ALB --> Spring["Spring Boot ECS Fargate\n(Verifies JWT locally via JWKS + IAM Task Role)"]
```

---

## 5. Module 2 Hands-On Assignment
1. **Secrets + LocalStack Lab:** Store a mock JSON secret `{"username":"app","password":"secret"}` in LocalStack Secrets Manager (`aws --endpoint-url=http://localhost:4566 secretsmanager create-secret ...`), read it in Spring Boot using `CachedStripeSecretProvider` or Spring Cloud AWS, and verify zero passwords exist in `application.yml`.
2. **KMS Envelope Test:** Create a KMS key in LocalStack (`kms create-key`), run `TokenKmsCipherService.encryptForTenant("tenant-a", "secret")` and verify that trying `decryptForTenant("tenant-b", ciphertext)` throws **`KmsException` (InvalidCiphertextException)** because the Encryption Context mismatches!

---

## 6. Knowledge Check
1. *How do you cut KMS costs by ~99% on a bucket receiving 50M S3 uploads/month?* -> Enable **S3 Bucket Keys**.
2. *Why test AWS WAF managed rules in `Count` mode before `Block` mode?* -> Prevents blocking legitimate large JSON payloads or rich-text inputs (`SizeRestrictions_BODY` / XSS false positives).
3. *Does Spring Boot call Cognito's network endpoint on every incoming REST request to verify a JWT?* -> **No**; it validates the RS256 signature locally in memory against Cognito's cached JWKS public keys.

---

## 7. Official References
- [AWS WAF Developer Guide](https://docs.aws.amazon.com/waf/latest/developerguide/waf-chapter.html)
- [Spring Security OAuth2 Resource Server JWT](https://docs.spring.io/spring-security/reference/servlet/oauth2/resource-server/jwt.html)
