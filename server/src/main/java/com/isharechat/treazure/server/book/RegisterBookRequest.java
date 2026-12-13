package com.isharechat.treazure.server.book;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.Instant;
import java.util.UUID;

public record RegisterBookRequest(
        @NotNull UUID id,
        @NotBlank @Size(min = 1, max = 64) String name,
        @Size(min = 3, max = 8) String currency,
        @Size(max = 32) String icon,
        Integer sortOrder,
        /** 客户端上报的业务时间；缺省时服务端取 NOW()。 */
        Instant createdAt,
        Instant updatedAt) {
}
