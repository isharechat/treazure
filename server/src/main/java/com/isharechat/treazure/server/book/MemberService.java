package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.common.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** 退出 / 移除。所有成员状态变更都先锁账本同步控制行，与在途 Push 线性化。 */
@Service
public class MemberService {

    private final JdbcTemplate jdbc;
    private final BookGuard guard;
    private final BookEventRepository events;

    public MemberService(JdbcTemplate jdbc, BookGuard guard, BookEventRepository events) {
        this.jdbc = jdbc;
        this.guard = guard;
        this.events = events;
    }

    /** 主动退出：仅 EDITOR。账本必须始终有且仅有一个所有者。 */
    @Transactional
    public void leave(UUID bookId, UUID userId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        MemberRow member = guard.requireActiveMember(bookId, userId);
        if (member.isOwner()) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE",
                    "所有者不能直接退出，请先转让所有权或删除账本");
        }
        jdbc.update("""
                UPDATE book_members SET status = 'LEFT', left_at = NOW(), updated_at = NOW()
                WHERE book_id = ? AND user_id = ?
                """, bookId, userId);
        events.appendMemberEvent(bookId, userId, "LEFT", userId, "{}");
        events.appendBookEvent(bookId, "MEMBER_LEFT", "{\"user_id\":\"" + userId + "\"}");
    }

    /** 移除成员（OWNER）：不能移除自己。成员行保留为 REMOVED 作审计与重新邀请入口。 */
    @Transactional
    public void remove(UUID bookId, UUID targetUserId, UUID actorId) {
        guard.lockBook(bookId);
        guard.requireBookAlive(bookId);
        guard.requireOwner(bookId, actorId);
        if (targetUserId.equals(actorId)) {
            throw ApiException.of(HttpStatus.BAD_REQUEST, "CANNOT_REMOVE_SELF", "不能移除自己");
        }
        MemberRow target = guard.findMember(bookId, targetUserId)
                .filter(m -> "ACTIVE".equals(m.status()) || "INVITED".equals(m.status()))
                .orElseThrow(() -> ApiException.of(HttpStatus.NOT_FOUND, "MEMBER_NOT_FOUND", "该成员不存在或已不在账本中"));
        if (target.isOwner()) {
            throw ApiException.of(HttpStatus.FORBIDDEN, "FORBIDDEN_ROLE", "不能移除账本所有者");
        }
        jdbc.update("""
                UPDATE book_members SET status = 'REMOVED', removed_by = ?, left_at = NOW(), updated_at = NOW()
                WHERE book_id = ? AND user_id = ?
                """, actorId, bookId, targetUserId);
        events.appendMemberEvent(bookId, targetUserId, "REMOVED", actorId,
                "{\"by\":\"" + actorId + "\"}");
        events.appendBookEvent(bookId, "MEMBER_REMOVED",
                "{\"user_id\":\"" + targetUserId + "\",\"by\":\"" + actorId + "\"}");
    }
}
