package com.isharechat.treazure.server.book;

import java.time.Instant;
import java.util.UUID;

public record TransferRequestView(UUID id, UUID bookId, UUID fromUserId, UUID toUserId,
                                  String status, Instant createdAt, Instant decidedAt) {
}
