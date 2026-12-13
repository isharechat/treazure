package com.isharechat.treazure.server.sync;

import com.fasterxml.jackson.annotation.JsonProperty;
import java.util.UUID;

/** POST /books/{book_id}/sync/restore 请求体（06 §5）。仅 OWNER。 */
public record RestoreRequest(
        @JsonProperty("restore_request_id") UUID restoreRequestId,
        @JsonProperty("snapshot_id") UUID snapshotId,
        @JsonProperty("expected_epoch") Integer expectedEpoch) {
}
