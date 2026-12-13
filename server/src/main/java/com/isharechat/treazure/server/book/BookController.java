package com.isharechat.treazure.server.book;

import com.isharechat.treazure.server.security.AuthContext;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** 账本注册 / 列表 / 删除 / 退出 / 移除成员。身份一律来自 Access Token。 */
@RestController
@RequestMapping("/api/v1/books")
public class BookController {

    private final BookService bookService;
    private final MemberService memberService;

    public BookController(BookService bookService, MemberService memberService) {
        this.bookService = bookService;
        this.memberService = memberService;
    }

    @PostMapping
    public ResponseEntity<BookRegistrationResponse> register(
            @Valid @RequestBody RegisterBookRequest req,
            @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        BookRegistrationResult result = bookService.register(req, AuthContext.userId(), deviceId);
        return ResponseEntity.status(result.created() ? HttpStatus.CREATED : HttpStatus.OK).body(result.response());
    }

    @GetMapping
    public List<BookSummary> listMyBooks() {
        return bookService.listMyBooks(AuthContext.userId());
    }

    @DeleteMapping("/{bookId}")
    public ResponseEntity<Void> deleteBook(@PathVariable UUID bookId,
                                           @RequestHeader(value = "X-Device-Id", required = false) String deviceId) {
        bookService.deleteBook(bookId, AuthContext.userId(), deviceId);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/{bookId}/leave")
    public ResponseEntity<Void> leave(@PathVariable UUID bookId) {
        memberService.leave(bookId, AuthContext.userId());
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/{bookId}/members/{userId}")
    public ResponseEntity<Void> removeMember(@PathVariable UUID bookId, @PathVariable UUID userId) {
        memberService.remove(bookId, userId, AuthContext.userId());
        return ResponseEntity.noContent().build();
    }
}
