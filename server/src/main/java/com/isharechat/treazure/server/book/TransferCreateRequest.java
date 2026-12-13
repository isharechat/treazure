package com.isharechat.treazure.server.book;

import jakarta.validation.constraints.NotNull;
import java.util.UUID;

public record TransferCreateRequest(@NotNull UUID toUserId) {
}
