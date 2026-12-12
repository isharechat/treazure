package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.security.AuthContext;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/books")
public class InviteController {

    private final InviteService inviteService;

    public InviteController(InviteService inviteService) {
        this.inviteService = inviteService;
    }

    /** 生成一次性邀请码；明文只在这次响应里返回。 */
    @PostMapping("/{bookId}/invites")
    public ResponseEntity<InviteCreated> create(@PathVariable UUID bookId) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(inviteService.createInvite(bookId, AuthContext.userId()));
    }

    @DeleteMapping("/{bookId}/invites/{inviteId}")
    public ResponseEntity<Void> revoke(@PathVariable UUID bookId, @PathVariable UUID inviteId) {
        inviteService.revokeInvite(bookId, inviteId, AuthContext.userId());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/invites/accept")
    public AcceptInviteResponse accept(@Valid @RequestBody AcceptInviteRequest req) {
        return inviteService.accept(req.code(), AuthContext.userId());
    }
}
