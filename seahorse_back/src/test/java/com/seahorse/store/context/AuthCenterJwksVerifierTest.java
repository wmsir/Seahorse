package com.seahorse.store.context;

import io.jsonwebtoken.Claims;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.SignatureAlgorithm;
import org.junit.jupiter.api.Test;
import org.springframework.test.util.ReflectionTestUtils;

import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.interfaces.RSAPrivateKey;
import java.security.interfaces.RSAPublicKey;
import java.util.Date;
import java.util.List;
import java.util.Map;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicLong;

import static org.junit.jupiter.api.Assertions.*;

class AuthCenterJwksVerifierTest {

    private static KeyPair generateRsaKeyPair() throws Exception {
        KeyPairGenerator kpg = KeyPairGenerator.getInstance("RSA");
        kpg.initialize(2048);
        return kpg.generateKeyPair();
    }

    private static AuthCenterJwksVerifier createVerifierWithKey(String kid, RSAPublicKey publicKey) {
        AuthCenterJwksVerifier verifier = new AuthCenterJwksVerifier();
        Map<String, RSAPublicKey> map = new ConcurrentHashMap<>();
        map.put(kid, publicKey);
        ReflectionTestUtils.setField(verifier, "keyMap", map);
        ((AtomicLong) ReflectionTestUtils.getField(verifier, "expiresAtMs"))
                .set(System.currentTimeMillis() + 300_000L);
        return verifier;
    }

    @Test
    void rejectsTokenWithoutExpirationClaim() throws Exception {
        KeyPair kp = generateRsaKeyPair();
        AuthCenterJwksVerifier verifier = createVerifierWithKey("fwpt-sh-1", (RSAPublicKey) kp.getPublic());

        String noExpToken = Jwts.builder()
                .setHeaderParam("kid", "fwpt-sh-1")
                .setIssuer("https://fwpt.cn/auth")
                .setSubject("usr-seahorse-001")
                .claim("aud", List.of("seahorse-desktop"))
                .setIssuedAt(new Date())
                .signWith((RSAPrivateKey) kp.getPrivate(), SignatureAlgorithm.RS256)
                .compact();

        assertNull(verifier.verifyToken(noExpToken), "Token without exp claim must be rejected");
    }

    @Test
    void acceptsSeahorseDesktopAudienceAndExtractsLegacyOneId() throws Exception {
        KeyPair kp = generateRsaKeyPair();
        AuthCenterJwksVerifier verifier = createVerifierWithKey("fwpt-sh-2", (RSAPublicKey) kp.getPublic());

        String desktopToken = Jwts.builder()
                .setHeaderParam("kid", "fwpt-sh-2")
                .setIssuer("https://fwpt.cn/auth")
                .setSubject("usr-seahorse-002")
                .claim("aud", List.of("seahorse-desktop"))
                .claim("legacy_oneid_id", 1024L)
                .setIssuedAt(new Date())
                .setExpiration(new Date(System.currentTimeMillis() + 300_000L))
                .signWith((RSAPrivateKey) kp.getPrivate(), SignatureAlgorithm.RS256)
                .compact();

        Claims claims = verifier.verifyToken(desktopToken);
        assertNotNull(claims, "seahorse-desktop audience should be accepted");
        assertEquals("usr-seahorse-002", claims.getSubject());
        assertEquals(1024L, AuthCenterJwksVerifier.extractLegacyOneId(claims));

        String wrongAudToken = Jwts.builder()
                .setHeaderParam("kid", "fwpt-sh-2")
                .setIssuer("https://fwpt.cn/auth")
                .setSubject("usr-seahorse-002")
                .claim("aud", List.of("unknown-client"))
                .setIssuedAt(new Date())
                .setExpiration(new Date(System.currentTimeMillis() + 300_000L))
                .signWith((RSAPrivateKey) kp.getPrivate(), SignatureAlgorithm.RS256)
                .compact();

        assertNull(verifier.verifyToken(wrongAudToken), "Unrecognized audience must be rejected");
    }

    @Test
    void jwtAuthFilterDefaultsOneIdBaseUrlToHttpsFwptDomain() {
        JwtAuthFilter filter = new JwtAuthFilter(null, null, new AuthCenterJwksVerifier(), null);
        String oneIdBaseUrl = (String) ReflectionTestUtils.getField(filter, "oneIdBaseUrl");
        assertEquals("https://fwpt.cn", oneIdBaseUrl);
    }
}
