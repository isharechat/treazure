/// 认证、账本共享、邀请与所有权转让模型与接口（纯 Dart）。
library;

import 'sync_models.dart';

class AuthSession {
  const AuthSession({
    required this.userId,
    required this.username,
    required this.displayName,
    required this.accessToken,
    required this.refreshToken,
  });

  final String userId;
  final String username;
  final String displayName;
  final String accessToken;
  final String refreshToken;

  Map<String, Object?> toJson() => {
    'user_id': userId,
    'username': username,
    'display_name': displayName,
    'access_token': accessToken,
    'refresh_token': refreshToken,
  };

  static AuthSession? fromJson(Map<String, Object?>? json) {
    if (json == null) return null;
    final userId = json['user_id'];
    final username = json['username'];
    final displayName = json['display_name'];
    final accessToken = json['access_token'];
    final refreshToken = json['refresh_token'];
    if (userId is! String ||
        username is! String ||
        displayName is! String ||
        accessToken is! String ||
        refreshToken is! String) {
      return null;
    }
    return AuthSession(
      userId: userId,
      username: username,
      displayName: displayName,
      accessToken: accessToken,
      refreshToken: refreshToken,
    );
  }
}

class BookInviteInfo {
  const BookInviteInfo({
    required this.inviteId,
    required this.code,
    required this.role,
    required this.expiresAtMs,
  });

  final String inviteId;
  final String code;
  final String role;
  final int expiresAtMs;
}

class AcceptInviteResult {
  const AcceptInviteResult({
    required this.bookId,
    required this.role,
    required this.epoch,
    required this.currentSeq,
    required this.memberCount,
  });

  final String bookId;
  final String role;
  final int epoch;
  final int currentSeq;
  final int memberCount;
}

class TransferRequestInfo {
  const TransferRequestInfo({
    required this.id,
    required this.bookId,
    required this.fromUserId,
    required this.toUserId,
    required this.status,
    required this.createdAtMs,
    this.toDisplayName,
    this.decidedAtMs,
  });

  final String id;
  final String bookId;
  final String fromUserId;
  final String toUserId;
  final String status;
  final int createdAtMs;
  final String? toDisplayName;
  final int? decidedAtMs;

  Map<String, Object?> toJson() => {
    'id': id,
    'book_id': bookId,
    'from_user_id': fromUserId,
    'to_user_id': toUserId,
    'status': status,
    'created_at_ms': createdAtMs,
    if (toDisplayName != null) 'to_display_name': toDisplayName,
    if (decidedAtMs != null) 'decided_at_ms': decidedAtMs,
  };

  static TransferRequestInfo? fromJson(Map<String, Object?>? json) {
    if (json == null) return null;
    final id = json['id'];
    final bookId = json['book_id'];
    final fromUserId = json['from_user_id'];
    final toUserId = json['to_user_id'];
    final status = json['status'];
    final createdAtMs = json['created_at_ms'];
    if (id is! String ||
        bookId is! String ||
        fromUserId is! String ||
        toUserId is! String ||
        status is! String ||
        createdAtMs is! int) {
      return null;
    }
    return TransferRequestInfo(
      id: id,
      bookId: bookId,
      fromUserId: fromUserId,
      toUserId: toUserId,
      status: status,
      createdAtMs: createdAtMs,
      toDisplayName: json['to_display_name'] as String?,
      decidedAtMs: json['decided_at_ms'] as int?,
    );
  }
}

/// 认证、账本共享、成员、转让及手动快照管理接口。
abstract interface class AuthBookApi {
  Future<AuthSession> register({
    required String username,
    required String password,
    required String displayName,
  });

  Future<AuthSession> login({
    required String username,
    required String password,
  });

  Future<void> logout(String? refreshToken);

  Future<void> deleteBook(String bookId);

  Future<void> leaveBook(String bookId);

  Future<void> removeMember({
    required String bookId,
    required String targetUserId,
  });

  Future<BookInviteInfo> createInvite(String bookId);

  Future<void> revokeInvite({
    required String bookId,
    required String inviteId,
  });

  Future<AcceptInviteResult> acceptInvite(String code);

  Future<TransferRequestInfo> createTransfer({
    required String bookId,
    required String toUserId,
  });

  Future<void> acceptTransfer({
    required String bookId,
    required String requestId,
  });

  Future<void> declineTransfer({
    required String bookId,
    required String requestId,
  });

  Future<void> cancelTransfer({
    required String bookId,
    required String requestId,
  });

  Future<RemoteSnapshot> createSnapshot({
    required String bookId,
    required int epoch,
  });

  Future<RemoteSnapshot> uploadSnapshot({
    required String bookId,
    required int epoch,
    required List<int> bytes,
    required String checksumSha256,
  });
}
