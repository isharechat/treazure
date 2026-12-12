package com.isharechat.treazure.server.util;

import java.security.SecureRandom;
import java.util.UUID;

/**
 * UUIDv7 生成器（RFC 9562）：48 位毫秒时间戳 + 74 位随机。
 * 服务端生成的实体（users / refresh_tokens / 邀请码 / 冲突 / 快照）统一用它，
 * 保证按时间近似有序，便于索引与排障。
 */
public final class UuidV7 {

    private static final SecureRandom RANDOM = new SecureRandom();

    private UuidV7() {
    }

    public static UUID randomUuid() {
        long millis = System.currentTimeMillis();
        byte[] rand = new byte[10];
        RANDOM.nextBytes(rand);

        long msb = (millis & 0xFFFFFFFFFFFFL) << 16;
        // version 7
        msb |= (0x7L << 12);
        msb |= ((rand[0] & 0x0FL) << 8) | (rand[1] & 0xFFL);

        long lsb = 0L;
        for (int i = 2; i < 10; i++) {
            lsb = (lsb << 8) | (rand[i] & 0xFFL);
        }
        // variant RFC 4122
        lsb = (lsb & 0x3FFFFFFFFFFFFFFFL) | 0x8000000000000000L;
        return new UUID(msb, lsb);
    }
}
