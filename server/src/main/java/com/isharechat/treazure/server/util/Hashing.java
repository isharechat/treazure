package com.isharechat.treazure.server.util;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;

/**
 * 哈希工具：Refresh Token 用 SHA-256（高熵随机串，无需加盐）；
 * 邀请码是 8 位短码，用 HMAC-SHA256（密钥来自服务端配置）避免离线爆破。
 */
public final class Hashing {

    private Hashing() {
    }

    public static String sha256Hex(String input) {
        return HexFormat.of().formatHex(digest("SHA-256", input.getBytes(StandardCharsets.UTF_8)));
    }

    public static String hmacSha256Hex(String pepper, String input) {
        try {
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(pepper.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            return HexFormat.of().formatHex(mac.doFinal(input.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception e) {
            throw new IllegalStateException("HMAC 计算失败", e);
        }
    }

    public static byte[] digest(String algorithm, byte[] input) {
        try {
            return MessageDigest.getInstance(algorithm).digest(input);
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException("摘要算法不可用: " + algorithm, e);
        }
    }
}
