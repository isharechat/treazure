package com.isharechat.treazure.server.book;

import java.util.UUID;

public record BookRegistrationResponse(UUID bookId, int epoch, long currentSeq, String role) {
}
