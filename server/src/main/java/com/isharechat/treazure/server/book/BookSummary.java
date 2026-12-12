package com.isharechat.treazure.server.book;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

/**
 * GET /api/v1/books 的返回项。服务端是成员关系的唯一真相，客户端据此重建本地目录。
 * members 只暴露 ACTIVE / INVITED 成员与调用者本人（已退出 / 被移除者的昵称不外泄）。
 */
public record BookSummary(UUID bookId, String name, String currency, String icon, Integer sortOrder,
                          boolean isDeleted, String role, String membershipStatus, int memberCount,
                          Integer epoch, Long currentSeq, Instant removedAt, UUID removedBy,
                          List<MemberView> members) {
}
