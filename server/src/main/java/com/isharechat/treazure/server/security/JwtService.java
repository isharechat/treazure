package com.isharechat.treazure.server.security;

import com.isharechat.treazure.server.config.TreazureProperties;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.JWSSigner;
import com.nimbusds.jose.JWSVerifier;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jose.crypto.MACVerifier;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Date;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Service;

/** Access Token 签发与校验（HS256）。Refresh Token 不走 JWT，见 RefreshTokenRepository。 */
@Service
public class JwtService {

    private final byte[] secret;
    private final String issuer;
    private final long accessTtlSeconds;

    public JwtService(TreazureProperties props) {
        String raw = props.getJwt().getSecret();
        if (raw == null || raw.getBytes(StandardCharsets.UTF_8).length < 32) {
            throw new IllegalStateException("JWT_SECRET 未配置或短于 32 字节，服务端拒绝启动");
        }
        this.secret = raw.getBytes(StandardCharsets.UTF_8);
        this.issuer = props.getJwt().getIssuer();
        this.accessTtlSeconds = props.getJwt().getAccessTtl().toSeconds();
    }

    public long accessTtlSeconds() {
        return accessTtlSeconds;
    }

    public String issueAccessToken(UUID userId, String username, String displayName) {
        Instant now = Instant.now();
        JWTClaimsSet claims = new JWTClaimsSet.Builder()
                .issuer(issuer)
                .subject(userId.toString())
                .claim("username", username)
                .claim("display_name", displayName)
                .issueTime(Date.from(now))
                .expirationTime(Date.from(now.plusSeconds(accessTtlSeconds)))
                .build();
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS256), claims);
        try {
            JWSSigner signer = new MACSigner(secret);
            jwt.sign(signer);
        } catch (Exception e) {
            throw new IllegalStateException("Access Token 签发失败", e);
        }
        return jwt.serialize();
    }

    public Optional<AuthPrincipal> verify(String token) {
        try {
            SignedJWT jwt = SignedJWT.parse(token);
            JWSVerifier verifier = new MACVerifier(secret);
            if (!jwt.verify(verifier)) {
                return Optional.empty();
            }
            JWTClaimsSet claims = jwt.getJWTClaimsSet();
            if (!issuer.equals(claims.getIssuer())) {
                return Optional.empty();
            }
            if (claims.getExpirationTime() == null || claims.getExpirationTime().toInstant().isBefore(Instant.now())) {
                return Optional.empty();
            }
            return Optional.of(new AuthPrincipal(
                    UUID.fromString(claims.getSubject()),
                    claims.getStringClaim("username"),
                    claims.getStringClaim("display_name")));
        } catch (Exception e) {
            return Optional.empty();
        }
    }
}
