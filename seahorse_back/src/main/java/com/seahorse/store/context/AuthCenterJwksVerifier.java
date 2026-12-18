package com.seahorse.store.context;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;

import java.math.BigInteger;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.interfaces.RSAPublicKey;
import java.security.spec.RSAPublicKeySpec;
import java.time.Duration;
import java.util.Arrays;
import java.util.Base64;
import java.util.Collection;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;
import java.util.stream.Collectors;

/**
 * FWPT 统一认证中心 (OneID 2.0) JWKS 本地零 RPC 验签器。
 * 定期缓存 /.well-known/jwks.json 公钥（默认 5 分钟），业务请求全程毫秒级内存校验 RS256。
 */
@Slf4j
@Component
public class AuthCenterJwksVerifier {

    private static final long JWKS_CACHE_TTL_MS = 300_000L;
    private static final long UNKNOWN_KID_COOLDOWN_MS = 15_000L;

    @Value("${seahorse.auth-center.jwks-url:https://fwpt.cn/auth/.well-known/jwks.json}")
    private String jwksUrl = "https://fwpt.cn/auth/.well-known/jwks.json";

    @Value("${seahorse.auth-center.issuer:https://fwpt.cn/auth}")
    private String expectedIssuer = "https://fwpt.cn/auth";

    @Value("${seahorse.auth-center.allowed-audiences:seahorse-web,seahorse-app,seahorse-desktop,fwpt-all}")
    private String allowedAudiencesRaw = "seahorse-web,seahorse-app,seahorse-desktop,fwpt-all";

    private static final HttpClient HTTP = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(2))
            .build();
    private static final ObjectMapper MAPPER = new ObjectMapper();

    private volatile Map<String, RSAPublicKey> keyMap = new ConcurrentHashMap<>();
    private final AtomicLong expiresAtMs = new AtomicLong(0L);
    private final AtomicLong lastForceRefreshMs = new AtomicLong(0L);
    private final Object refreshLock = new Object();

    public Claims verifyToken(String token) {
        if (!StringUtils.hasText(token)) {
            return null;
        }
        String[] parts = token.trim().split("\\.", -1);
        if (parts.length != 3 || parts[0].isEmpty() || parts[1].isEmpty() || parts[2].isEmpty()) {
            return null;
        }
        try {
            byte[] hdrBytes = Base64.getUrlDecoder().decode(parts[0]);
            JsonNode hdr = MAPPER.readTree(hdrBytes);
            if (!"RS256".equalsIgnoreCase(hdr.path("alg").asText(""))) {
                return null;
            }
            String kid = hdr.path("kid").asText("");
            if (!StringUtils.hasText(kid)) {
                log.debug("AuthCenter RS256 令牌缺少 kid 头，拒绝验签");
                return null;
            }
            RSAPublicKey pubKey = resolveKey(kid);
            if (pubKey == null) {
                return null;
            }
            Claims claims = Jwts.parserBuilder()
                    .setSigningKey(pubKey)
                    .requireIssuer(expectedIssuer)
                    .setAllowedClockSkewSeconds(10)
                    .build()
                    .parseClaimsJws(token.trim())
                    .getBody();
            if (claims.getExpiration() == null) {
                log.debug("AuthCenter RS256 令牌缺少 exp 声明，拒绝验签");
                return null;
            }
            if (!StringUtils.hasText(claims.getSubject())) {
                log.debug("AuthCenter RS256 令牌缺少 sub 声明，拒绝验签");
                return null;
            }
            if (!hasAllowedAudience(claims)) {
                log.debug("AuthCenter RS256 令牌 aud 校验未通过: aud={}", claims.get("aud"));
                return null;
            }
            return claims;
        } catch (Exception e) {
            log.debug("AuthCenter RS256 令牌校验未通过: {}", e.getMessage());
            return null;
        }
    }

    /**
     * 安全提取令牌中的 legacy_oneid_id 正整数声明（兼容 Number 与十进制字符串形式）
     */
    public static Long extractLegacyOneId(Claims claims) {
        if (claims == null) {
            return null;
        }
        Object raw = claims.get("legacy_oneid_id");
        if (raw instanceof Number n) {
            long val = n.longValue();
            return val > 0L ? val : null;
        }
        if (raw instanceof String s && StringUtils.hasText(s)) {
            try {
                long val = Long.parseLong(s.trim());
                return val > 0L ? val : null;
            } catch (NumberFormatException ignored) {
                return null;
            }
        }
        return null;
    }

    private boolean hasAllowedAudience(Claims claims) {
        if (claims == null || !StringUtils.hasText(allowedAudiencesRaw)) {
            return false;
        }
        Set<String> allowed = Arrays.stream(allowedAudiencesRaw.split(","))
                .map(String::trim)
                .filter(StringUtils::hasText)
                .collect(Collectors.toSet());
        if (allowed.isEmpty()) {
            return false;
        }
        Object rawAud = claims.get("aud");
        if (rawAud instanceof String s) {
            return allowed.contains(s.trim());
        }
        if (rawAud instanceof Collection<?> col) {
            for (Object item : col) {
                if (item != null && allowed.contains(item.toString().trim())) {
                    return true;
                }
            }
            return false;
        }
        String singleAud = claims.getAudience();
        return StringUtils.hasText(singleAud) && allowed.contains(singleAud.trim());
    }

    private RSAPublicKey resolveKey(String kid) {
        if (!StringUtils.hasText(kid)) {
            return null;
        }
        long now = System.currentTimeMillis();
        Map<String, RSAPublicKey> cur = keyMap;
        if (now > expiresAtMs.get() || cur.isEmpty()) {
            refreshJwks(false);
            cur = keyMap;
        }
        RSAPublicKey found = cur.get(kid.trim());
        if (found != null) {
            return found;
        }
        if (now - lastForceRefreshMs.get() > UNKNOWN_KID_COOLDOWN_MS) {
            refreshJwks(true);
            cur = keyMap;
        }
        return cur.get(kid.trim());
    }

    private void refreshJwks(boolean force) {
        synchronized (refreshLock) {
            long now = System.currentTimeMillis();
            if (!force && now <= expiresAtMs.get() && !keyMap.isEmpty()) {
                return;
            }
            if (force && now - lastForceRefreshMs.get() <= UNKNOWN_KID_COOLDOWN_MS) {
                return;
            }
            if (force) {
                lastForceRefreshMs.set(now);
            }
            if (!StringUtils.hasText(jwksUrl)) {
                return;
            }
            try {
                HttpRequest req = HttpRequest.newBuilder()
                        .uri(URI.create(jwksUrl))
                        .timeout(Duration.ofSeconds(3))
                        .header("Accept", "application/json")
                        .GET()
                        .build();
                HttpResponse<String> resp = HTTP.send(req, HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
                if (resp.statusCode() != 200 || !StringUtils.hasText(resp.body())) {
                    return;
                }
                JsonNode root = MAPPER.readTree(resp.body());
                JsonNode keysNode = root.path("keys");
                if (!keysNode.isArray()) {
                    return;
                }
                Map<String, RSAPublicKey> next = new ConcurrentHashMap<>();
                KeyFactory kf = KeyFactory.getInstance("RSA");
                for (JsonNode k : keysNode) {
                    if (!"RSA".equalsIgnoreCase(k.path("kty").asText(""))) {
                        continue;
                    }
                    String use = k.path("use").asText("");
                    if (StringUtils.hasText(use) && !"sig".equalsIgnoreCase(use)) {
                        continue;
                    }
                    String alg = k.path("alg").asText("");
                    if (StringUtils.hasText(alg) && !"RS256".equalsIgnoreCase(alg)) {
                        continue;
                    }
                    String kid = k.path("kid").asText("");
                    String nStr = k.path("n").asText("");
                    String eStr = k.path("e").asText("");
                    if (!StringUtils.hasText(kid) || !StringUtils.hasText(nStr) || !StringUtils.hasText(eStr)) {
                        continue;
                    }
                    BigInteger n = new BigInteger(1, Base64.getUrlDecoder().decode(nStr));
                    BigInteger e = new BigInteger(1, Base64.getUrlDecoder().decode(eStr));
                    RSAPublicKey pub = (RSAPublicKey) kf.generatePublic(new RSAPublicKeySpec(n, e));
                    next.put(kid, pub);
                }
                if (!next.isEmpty()) {
                    keyMap = next;
                    expiresAtMs.set(now + JWKS_CACHE_TTL_MS);
                    log.info("已刷新 FWPT Auth Center JWKS 公钥集, 数量={}", next.size());
                }
            } catch (Exception e) {
                log.warn("拉取 FWPT Auth Center JWKS 失败 ({}): {}", jwksUrl, e.getMessage());
            }
        }
    }
}
