package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.security.AuthContext;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/books/{bookId}/transfer")
public class TransferController {

    private final TransferService transferService;

    public TransferController(TransferService transferService) {
        this.transferService = transferService;
    }

    @PostMapping
    public ResponseEntity<TransferRequestView> create(@PathVariable UUID bookId,
                                                      @Valid @RequestBody TransferCreateRequest req) {
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(transferService.create(bookId, req.toUserId(), AuthContext.userId()));
    }

    @PostMapping("/{requestId}/accept")
    public ResponseEntity<Void> accept(@PathVariable UUID bookId, @PathVariable UUID requestId) {
        transferService.accept(bookId, requestId, AuthContext.userId());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{requestId}/decline")
    public ResponseEntity<Void> decline(@PathVariable UUID bookId, @PathVariable UUID requestId) {
        transferService.decline(bookId, requestId, AuthContext.userId());
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{requestId}/cancel")
    public ResponseEntity<Void> cancel(@PathVariable UUID bookId, @PathVariable UUID requestId) {
        transferService.cancel(bookId, requestId, AuthContext.userId());
        return ResponseEntity.noContent().build();
    }
}
