package com.isharechat.treazure.server.book;

import java.time.Instant;
import java.util.UUID;

/** book_members 当前状态行。 */
public record MemberRow(UUID bookId, UUID userId, String role, String status,
                        Instant joinedAt, Instant leftAt, UUID removedBy, Instant updatedAt) {

    public boolean isOwner() {
        return "OWNER".equals(role);
    }
}
