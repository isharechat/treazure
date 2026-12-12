/// 领域层异常。纯 Dart。
library;

/// 领域校验失败（金额越界、长度越界、枚举非法、账单形态非法）。
class LedgerValidationException implements Exception {
  const LedgerValidationException(this.message);

  final String message;

  @override
  String toString() => 'LedgerValidationException: $message';
}

/// 角色断言失败：当前成员角色不足以执行该操作。
///
/// 由数据层在**事务内**抛出，此时事务回滚，**不产生任何脏行**。
class InsufficientRoleException implements Exception {
  const InsufficientRoleException({
    required this.operation,
    required this.requiredRole,
    required this.actualRole,
    required this.membershipStatus,
  });

  /// 被拒绝的操作描述，例如 `accounts.insert`。
  final String operation;

  /// 该操作要求的角色。
  final String requiredRole;

  /// 本库 `sync_states.role` 缓存的实际角色。
  final String actualRole;

  /// 本库 `sync_states.membership_status` 缓存的实际成员状态。
  final String membershipStatus;

  @override
  String toString() =>
      'InsufficientRoleException: $operation 需要 $requiredRole，'
      '当前 role=$actualRole membershipStatus=$membershipStatus';
}

/// 试图直接编辑冲突冻结行（`sync_status = 2`）。
class ConflictRowFrozenException implements Exception {
  const ConflictRowFrozenException({required this.entity, required this.rowId});

  final String entity;
  final String rowId;

  @override
  String toString() =>
      'ConflictRowFrozenException: $entity/$rowId 处于冲突冻结状态，'
      '只能通过显式合并修改';
}

