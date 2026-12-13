package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.common.ApiException;
import com.isharechat.treazure.server.security.AuthContext;
import jakarta.servlet.http.HttpServletRequest;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.core.io.InputStreamResource;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * 同步接口入口（02 §2–§7、§9–§10）。
 *
 * 身份只来自已验证的 Access Token；纪元与设备号来自 SyncHeaderInterceptor 解析出的 request attribute。
 * 路径上的 {bookId} 只用于定位，不等于授权——每个接口都独立校验成员资格。
 */
@RestController
@RequestMapping("/api/v1/books")
public class SyncController {

    private final SyncStateService stateService;
    private final PushService pushService;
    private final PullService pullService;
    private final SyncSnapshotService snapshotService;
    private final RestoreService restoreService;
    private final ConflictService conflictService;
    private final BookEventService eventService;
    private final SnapshotManagementService snapshotManagement;

    public SyncController(SyncStateService stateService, PushService pushService, PullService pullService,
                          SyncSnapshotService snapshotService, RestoreService restoreService,
                          ConflictService conflictService, BookEventService eventService,
                          SnapshotManagementService snapshotManagement) {
        this.stateService = stateService;
        this.pushService = pushService;
        this.pullService = pullService;
        this.snapshotService = snapshotService;
        this.restoreService = restoreService;
        this.conflictService = conflictService;
        this.eventService = eventService;
        this.snapshotManagement = snapshotManagement;
    }

    @GetMapping("/{bookId}/sync/state")
    public Map<String, Object> state(@PathVariable UUID bookId) {
        return stateService.state(bookId, AuthContext.userId());
    }

    @PostMapping("/{bookId}/sync/push")
    public Map<String, Object> push(@PathVariable UUID bookId,
                                    @RequestBody PushRequest req,
                                    @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch,
                                    @RequestAttribute(SyncHeaderInterceptor.ATTR_DEVICE_ID) String deviceId,
                                    HttpServletRequest request) {
        return pushService.push(bookId, AuthContext.userId(), deviceId, epoch, req,
                request.getContentLengthLong());
    }

    @GetMapping("/{bookId}/sync/pull")
    public Map<String, Object> pull(@PathVariable UUID bookId,
                                    @RequestParam(defaultValue = "0") long cursor,
                                    @RequestParam(required = false) Integer limit,
                                    @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch) {
        return pullService.pull(bookId, AuthContext.userId(), epoch, cursor, limit);
    }

    @GetMapping("/{bookId}/sync/snapshot")
    public Map<String, Object> snapshot(@PathVariable UUID bookId,
                                        @RequestParam(required = false) String cursor,
                                        @RequestParam(required = false) Integer limit,
                                        @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch) {
        return snapshotService.snapshot(bookId, AuthContext.userId(), epoch, cursor, limit);
    }

    @PostMapping("/{bookId}/sync/restore")
    public Map<String, Object> restore(@PathVariable UUID bookId,
                                       @RequestBody RestoreRequest req,
                                       @RequestAttribute(SyncHeaderInterceptor.ATTR_DEVICE_ID) String deviceId) {
        return restoreService.restore(bookId, AuthContext.userId(), deviceId, req);
    }

    @GetMapping("/{bookId}/sync/restore/impact")
    public Map<String, Object> restoreImpact(@PathVariable UUID bookId,
                                             @RequestParam("snapshot_id") UUID snapshotId,
                                             @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch) {
        return restoreService.impact(bookId, AuthContext.userId(), epoch, snapshotId);
    }

    @GetMapping("/{bookId}/sync/conflicts")
    public List<Map<String, Object>> conflicts(@PathVariable UUID bookId,
                                               @RequestParam(required = false) String status,
                                               @RequestParam(name = "changed_since", required = false) String changedSince,
                                               @RequestParam(required = false) Integer limit,
                                               @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch) {
        return conflictService.list(bookId, AuthContext.userId(), epoch, status, parseInstant(changedSince), limit);
    }

    @PostMapping("/{bookId}/sync/conflicts/{conflictId}/resolve")
    public Map<String, Object> resolve(@PathVariable UUID bookId,
                                       @PathVariable UUID conflictId,
                                       @RequestBody ResolveRequest req,
                                       @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch,
                                       @RequestAttribute(SyncHeaderInterceptor.ATTR_DEVICE_ID) String deviceId) {
        return conflictService.resolve(bookId, AuthContext.userId(), deviceId, epoch, conflictId, req);
    }

    @GetMapping("/{bookId}/events")
    public Map<String, Object> events(@PathVariable UUID bookId,
                                      @RequestParam(name = "after_id", required = false) Long afterId,
                                      @RequestParam(required = false) Integer limit) {
        return eventService.events(bookId, AuthContext.userId(), afterId, limit);
    }

    @GetMapping("/{bookId}/sync/snapshots")
    public List<Map<String, Object>> snapshots(@PathVariable UUID bookId,
                                               @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch) {
        return snapshotManagement.list(bookId, AuthContext.userId(), epoch);
    }

    @PostMapping("/{bookId}/sync/snapshots")
    public ResponseEntity<Map<String, Object>> createSnapshot(
            @PathVariable UUID bookId,
            @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch,
            @RequestAttribute(SyncHeaderInterceptor.ATTR_DEVICE_ID) String deviceId) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(snapshotManagement.create(bookId, AuthContext.userId(), deviceId, epoch));
    }

    @PostMapping("/{bookId}/sync/snapshots/upload")
    public ResponseEntity<Map<String, Object>> uploadSnapshot(
            @PathVariable UUID bookId,
            @RequestBody(required = false) byte[] body,
            @RequestHeader(value = "X-Checksum-Sha256", required = false) String checksum,
            @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch,
            @RequestAttribute(SyncHeaderInterceptor.ATTR_DEVICE_ID) String deviceId) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(snapshotManagement.upload(bookId, AuthContext.userId(), deviceId, epoch, body, checksum));
    }

    @GetMapping("/{bookId}/sync/snapshots/{snapshotId}/download")
    public ResponseEntity<InputStreamResource> downloadSnapshot(
            @PathVariable UUID bookId,
            @PathVariable UUID snapshotId,
            @RequestAttribute(SyncHeaderInterceptor.ATTR_EPOCH) int epoch) {
        SnapshotManagementService.Download download =
                snapshotManagement.download(bookId, AuthContext.userId(), epoch, snapshotId);

        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_OCTET_STREAM);
        headers.set("X-Checksum-Sha256", download.checksumSha256());
        headers.set("X-Format-Version", String.valueOf(download.formatVersion()));
        headers.setContentDisposition(org.springframework.http.ContentDisposition.attachment()
                .filename(download.snapshotId() + ".snap").build());
        if (download.sizeBytes() > 0) {
            headers.setContentLength(download.sizeBytes());
        }
        return ResponseEntity.ok().headers(headers).body(new InputStreamResource(download.stream()));
    }

    private static Instant parseInstant(String value) {
        if (value == null || value.isBlank()) {
            return null;
        }
        try {
            return SyncRowCodec.parseInstant(value, "changed_since");
        } catch (RowRejected e) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "VALIDATION_FAILED", "changed_since 必须是 RFC3339 时间");
        }
    }
}
