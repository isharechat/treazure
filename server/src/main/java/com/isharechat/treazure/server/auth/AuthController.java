package com.isharechat.treazure.server.auth;

import com.isharechat.treazure.server.security.AuthContext;
import jakarta.validation.Valid;
import java.util.LinkedHashMap;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/auth")
public class AuthController {

    private final AuthService authService;

    public AuthController(AuthService authService) {
        this.authService = authService;
    }

    @PostMapping("/register")
    public ResponseEntity<TokenResponse> register(@Valid @RequestBody RegisterRequest req,
                                                  @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        return ResponseEntity.status(HttpStatus.CREATED).body(authService.register(req, deviceId));
    }

    @PostMapping("/login")
    public TokenResponse login(@Valid @RequestBody LoginRequest req,
                               @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        return authService.login(req, deviceId);
    }

    @PostMapping("/refresh")
    public TokenResponse refresh(@Valid @RequestBody RefreshRequest req) {
        return authService.refresh(req);
    }

    @PostMapping("/logout")
    public ResponseEntity<Void> logout(@RequestBody(required = false) RefreshRequest req) {
        authService.logout(req == null ? null : req.refresh_token());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me")
    public Map<String, Object> me() {
        UserProfile p = authService.profile(AuthContext.require());
        return profileBody(p);
    }

    @PatchMapping("/me")
    public Map<String, Object> updateMe(@Valid @RequestBody ProfileUpdateRequest req) {
        return profileBody(authService.updateProfile(AuthContext.require(), req));
    }

    private static Map<String, Object> profileBody(UserProfile p) {
        Map<String, Object> body = new LinkedHashMap<>();
        body.put("user_id", p.userId());
        body.put("username", p.username());
        body.put("display_name", p.displayName());
        body.put("avatar_key", p.avatarKey());
        return body;
    }
}
