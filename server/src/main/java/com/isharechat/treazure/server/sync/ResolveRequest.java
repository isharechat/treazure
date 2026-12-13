package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.fasterxml.jackson.databind.JsonNode;
import java.util.List;
import java.util.UUID;

/** POST /books/{book_id}/sync/conflicts/{conflict_id}/resolve 请求体（02 §9.2）。 */
public record ResolveRequest(
        @JsonProperty("resolution") String resolution,
        @JsonProperty("fields") JsonNode fields,
        @JsonProperty("expected_server_version") Long expectedServerVersion,
        @JsonProperty("expected_open_conflict_ids") List<UUID> expectedOpenConflictIds) {
}
