package com.isharechat.treazure.server.book;

import java.util.UUID;

public record AcceptInviteResponse(UUID bookId, String role, int epoch, long currentSeq, int memberCount) {
}
