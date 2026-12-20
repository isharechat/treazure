package com.isharechat.treazure.server.auth;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.config.TreazureProperties;
import com.isharechat.treazure.server.security.AuthPrincipal;
import com.isharechat.treazure.server.security.JwtService;
import com.isharechat.treazure.server.user.User;
import com.isharechat.treazure.server.user.UserRepository;
import com.isharechat.treazure.server.util.Hashing;
import com.isharechat.treazure.server.util.UuidV7;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

@Service
public class AuthService {

    private static final int REFRESH_TOKEN_BYTES = 32;
    private static final Set<String> AVATAR_KEYS = Set.of(
            "default", "luo_xiaohei", "heixiu", "luo_xiaohei_avatar_sync", "heixiu_front",
            "cat", "fox", "bear", "rabbit");

    private final UserRepository users;
    private final UserProfileRepository profiles;
    private final RefreshTokenRepository refreshTokens;
    private final JwtService jwt;
    private final PasswordEncoder passwordEncoder;
    private final TreazureProperties props;
    private final TransactionTemplate tx;
    private final SecureRandom random = new SecureRandom();

    public AuthService(UserRepository users,
                       UserProfileRepository profiles,
                       RefreshTokenRepository refreshTokens,
                       JwtService jwt,
                       PasswordEncoder passwordEncoder,
                       TreazureProperties props,
                       TransactionTemplate tx) {
        this.users = users;
        this.profiles = profiles;
        this.refreshTokens = refreshTokens;
        this.jwt = jwt;
        this.passwordEncoder = passwordEncoder;
        this.props = props;
        this.tx = tx;
    }

    @Transactional
    public TokenResponse register(RegisterRequest req, String deviceId) {
        String username = req.username().trim();
        if (users.findByUsername(username).isPresent()) {
            throw ApiException.of(HttpStatus.CONFLICT, "USERNAME_TAKEN", "账号已存在");
        }
        User user;
        try {
            user = users.insert(username, req.display_name().trim(), passwordEncoder.encode(req.password()));
        } catch (DuplicateKeyException e) {
            throw ApiException.of(HttpStatus.CONFLICT, "USERNAME_TAKEN", "账号已存在");
        }
        return issue(user, UuidV7.randomUuid(), deviceId).response();
    }

    @Transactional
    public TokenResponse login(LoginRequest req, String deviceId) {
        User user = users.findByUsername(req.username().trim())
                .orElseThrow(AuthService::invalidCredentials);
        if (!passwordEncoder.matches(req.password(), user.passwordHash())) {
            throw invalidCredentials();
        }
        return issue(user, UuidV7.randomUuid(), deviceId).response();
    }

    /**
     * Refresh Token 轮换。客户端必须单飞刷新：同一个 token 被并发使用第二次时，
     * 服务端按「泄露」处理，整条 family 作废，强制重新登录。
     *
     * 注意：作废 family 的写入必须落库，因此不能在随后抛异常的事务里做——
     * 这里只把「插入新 token + 作废旧 token」放进事务，其余分支走自动提交。
     */
    public TokenResponse refresh(RefreshRequest req) {
        RefreshTokenRow row = refreshTokens.findByHash(Hashing.sha256Hex(req.refresh_token()))
                .orElseThrow(() -> ApiException.of(HttpStatus.UNAUTHORIZED, "INVALID_REFRESH_TOKEN", "Refresh Token 无效"));

        if (row.revokedAt() != null) {
            if (row.replacedBy() != null) {
                refreshTokens.revokeFamily(row.familyId());
                throw ApiException.of(HttpStatus.UNAUTHORIZED, "REFRESH_TOKEN_REUSED",
                        "Refresh Token 已被轮换，疑似泄露，请重新登录");
            }
            throw ApiException.of(HttpStatus.UNAUTHORIZED, "INVALID_REFRESH_TOKEN", "Refresh Token 已作废");
        }
        if (row.expiresAt().isBefore(Instant.now())) {
            throw ApiException.of(HttpStatus.UNAUTHORIZED, "REFRESH_TOKEN_EXPIRED", "Refresh Token 已过期");
        }

        User user = users.findById(row.userId())
                .orElseThrow(() -> ApiException.of(HttpStatus.UNAUTHORIZED, "INVALID_REFRESH_TOKEN", "账号不存在"));

        try {
            return tx.execute(status -> {
                Issued issued = issue(user, row.familyId(), row.deviceId());
                int rotated = refreshTokens.markRotated(row.id(), issued.refreshTokenId());
                if (rotated != 1) {
                    // 另一个并发请求已经轮换过这个 token：回滚本次插入，按泄露处理
                    throw new ConcurrentRotationException();
                }
                return issued.response();
            });
        } catch (ConcurrentRotationException e) {
            refreshTokens.revokeFamily(row.familyId());
            throw ApiException.of(HttpStatus.UNAUTHORIZED, "REFRESH_TOKEN_REUSED",
                    "Refresh Token 已被轮换，疑似泄露，请重新登录");
        }
    }

    @Transactional
    public void logout(String rawRefreshToken) {
        if (rawRefreshToken == null || rawRefreshToken.isBlank()) {
            return;
        }
        refreshTokens.findByHash(Hashing.sha256Hex(rawRefreshToken))
                .ifPresent(row -> refreshTokens.revokeFamily(row.familyId()));
    }

    public AuthPrincipal me(AuthPrincipal principal) {
        return users.findById(principal.userId())
                .map(u -> new AuthPrincipal(u.id(), u.username(), u.displayName()))
                .orElseThrow(() -> ApiException.of(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "账号不存在"));
    }

    public UserProfile profile(AuthPrincipal principal) {
        return profiles.findById(principal.userId())
                .orElseThrow(() -> ApiException.of(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "账号不存在"));
    }

    @Transactional
    public UserProfile updateProfile(AuthPrincipal principal, ProfileUpdateRequest req) {
        if (req == null || (req.displayName() == null && req.avatarKey() == null)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "至少提供 displayName 或 avatarKey");
        }
        String displayName = req.displayName() == null ? null : req.displayName().trim();
        if (displayName != null) {
            int codePoints = displayName.codePointCount(0, displayName.length());
            if (codePoints < 1 || codePoints > 64) {
                throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "displayName 长度 1–64");
            }
        }
        String avatarKey = req.avatarKey();
        if (avatarKey != null && !AVATAR_KEYS.contains(avatarKey)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "avatarKey 不在预设头像白名单中");
        }
        if (profiles.update(principal.userId(), displayName, avatarKey) != 1) {
            throw ApiException.of(HttpStatus.UNAUTHORIZED, "UNAUTHORIZED", "账号不存在");
        }
        return profile(principal);
    }

    private Issued issue(User user, UUID familyId, String deviceId) {
        String accessToken = jwt.issueAccessToken(user.id(), user.username(), user.displayName());
        byte[] raw = new byte[REFRESH_TOKEN_BYTES];
        random.nextBytes(raw);
        String refreshToken = Base64.getUrlEncoder().withoutPadding().encodeToString(raw);
        UUID refreshTokenId = UuidV7.randomUuid();
        refreshTokens.insert(
                refreshTokenId,
                user.id(),
                familyId,
                Hashing.sha256Hex(refreshToken),
                deviceId,
                Instant.now().plus(props.getJwt().getRefreshTtl()));
        return new Issued(refreshTokenId, new TokenResponse(user.id(), user.username(), user.displayName(),
                accessToken, refreshToken, "Bearer", jwt.accessTtlSeconds()));
    }

    private static ApiException invalidCredentials() {
        return ApiException.of(HttpStatus.UNAUTHORIZED, "INVALID_CREDENTIALS", "账号或密码错误");
    }

    private record Issued(UUID refreshTokenId, TokenResponse response) {
    }

    /** 标记「并发轮换」，由 refresh() 捕获后回滚并作废整条 family。 */
    private static class ConcurrentRotationException extends RuntimeException {
    }
}
