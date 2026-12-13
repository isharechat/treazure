package com.isharechat.treazure.server.sync;

import com.isharechat.treazure.server.book.MemberRow;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

/**
 * GET /books/{book_id}/sync/state（02 §2）：唯一不校验纪元的同步接口，但**必须做成员校验**
 * ——否则它就成了探测账本存在性的口子。
 */
@Service
public class SyncStateService {

    private final JdbcTemplate jdbc;
    private final SyncGuard guard;
    private final SyncTx tx;

    public SyncStateService(JdbcTemplate jdbc, SyncGuard guard, SyncTx tx) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.tx = tx;
    }

    public Map<String, Object> state(UUID bookId, UUID userId) {
        return tx.inReadOnly(() -> {
            SyncGuard.BookState state = guard.readState(bookId);
            MemberRow member = guard.requireActiveMember(bookId, userId);

            Map<String, Object> body = new LinkedHashMap<>();
            body.put("book_id", bookId);
            body.put("epoch", state.epoch());
            body.put("current_seq", state.currentSeq());
            body.put("min_valid_seq", state.minValidSeq());
            body.put("role", member.role());
            body.put("member_count", jdbc.queryForObject(
                    "SELECT count(*) FROM book_members WHERE book_id = ? AND status = 'ACTIVE'",
                    Integer.class, bookId));
            body.put("last_epoch_change", guard.lastEpochChange(bookId));
            body.put("last_restore", lastRestore(bookId));
            return body;
        });
    }

    private Map<String, Object> lastRestore(UUID bookId) {
        return jdbc.query("""
                SELECT restore_request_id, to_epoch FROM sync_restore_logs
                WHERE book_id = ? ORDER BY created_at DESC LIMIT 1
                """,
                (rs, n) -> {
                    Map<String, Object> restore = new LinkedHashMap<>();
                    restore.put("restore_request_id", rs.getObject("restore_request_id", UUID.class));
                    restore.put("to_epoch", rs.getInt("to_epoch"));
                    return restore;
                }, bookId).stream().findFirst().orElse(null);
    }
}
