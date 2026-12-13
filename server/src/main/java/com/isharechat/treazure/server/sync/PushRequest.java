package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.annotation.JsonProperty;
import com.fasterxml.jackson.databind.JsonNode;
import java.util.List;
import java.util.UUID;

/** POST /books/{book_id}/sync/push 请求体（02 §3）。不接受任何 user_id / role / conflict_resolution。 */
public record PushRequest(
        @JsonProperty("batch_id") UUID batchId,
        @JsonProperty("epoch") Integer epoch,
        @JsonProperty("changes") List<PushChange> changes) {

    public record PushChange(
            @JsonProperty("table") String table,
            @JsonProperty("id") UUID id,
            @JsonProperty("base_version") Long baseVersion,
            @JsonProperty("fields") JsonNode fields) {
    }
}
