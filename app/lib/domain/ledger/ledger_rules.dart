/// 领域层金额与文本规则。纯 Dart，禁止引入 `package:flutter/...` 与数据层。
///
/// 金额一律整数（ISO 4217 最小货币单位），禁止 `double`。
library;

import 'ledger_exceptions.dart';

/// 单笔金额上限：10^13 最小货币单位。超出不允许保存（与服务端 `chk_tx_amount` 一致）。
const int kMaxAmount = 10000000000000;

/// 账户类型白名单（与服务端 `chk_accounts_type` 一致）。
const Set<String> kAccountTypes = {
  'CASH',
  'DEBIT',
  'CREDIT',
  'EWALLET',
  'INVEST',
};

/// 账单类型：1 支出、2 收入、3 转账。
abstract final class TxType {
  static const int expense = 1;
  static const int income = 2;
  static const int transfer = 3;

  static const Set<int> values = {expense, income, transfer};
}

/// 仅在读取时将退款视作独立类型，数据库与同步协议仍写入收入和退款元数据。
const int refundFilterType = -1;

/// 账单扩展记录类型（存放在 `metadata_json['record_kind']` 中，与服务端 `chk_tx_type` 兼容）。
abstract final class TxRecordKind {
  static const String refund = 'refund';
}

/// `metadata_json` 退款关联键名。
const String kTxMetadataRecordKind = 'record_kind';
const String kTxMetadataRefundOf = 'refund_of';

/// 计算原支出的净支出金额（最小货币单位整数，下限为 0，禁止 `double`）。
int computeNetExpenseAmount({
  required int originalAmount,
  required int refundedAmount,
}) {
  if (originalAmount <= 0) return 0;
  if (refundedAmount <= 0) return originalAmount;
  final net = originalAmount - refundedAmount;
  return net < 0 ? 0 : net;
}

/// 分类类型：1 支出、2 收入。
abstract final class CategoryTxType {
  static const int expense = 1;
  static const int income = 2;

  static const Set<int> values = {expense, income};
}

/// 角色：两级。账本骨架（books / accounts / categories）仅 OWNER 可写。
abstract final class BookRole {
  static const String owner = 'OWNER';
  static const String editor = 'EDITOR';
}

/// 成员状态。仅 ACTIVE 成员可写。
abstract final class MembershipStatus {
  static const String invited = 'INVITED';
  static const String active = 'ACTIVE';
  static const String left = 'LEFT';
  static const String removed = 'REMOVED';
}

/// 同步状态：0 SYNCED、1 PENDING、2 CONFLICT、3 REJECTED。
abstract final class SyncStatus {
  static const int synced = 0;
  static const int pending = 1;
  static const int conflict = 2;
  static const int rejected = 3;
}

/// 服务端列长度（字符数）。客户端同步表**不使用** Drift `withLength`：
/// Drift 按 UTF-16 码元计数，PG `VARCHAR(n)` 按字符计数，含 emoji 的名称会在
/// 服务端合法、客户端校验失败，导致 Pull Apply 永久卡死。长度校验放这里，
/// 按 Unicode 码点（`runes.length`）与服务端保持一致。
abstract final class FieldLength {
  static const int name = 64;
  static const int currency = 8;
  static const int icon = 32;
  static const int colorHex = 16;
  static const int note = 255;
  static const int accountType = 24;
}

/// 按 Unicode 码点计数，与 PG `VARCHAR(n)` 口径一致。
int codePointLength(String value) => value.runes.length;

/// 校验金额：非负且不超过 [kMaxAmount]。
void checkAmount(int amount, {required String field}) {
  if (amount < 0 || amount > kMaxAmount) {
    throw LedgerValidationException(
      '$field 必须在 0..$kMaxAmount 之间（最小货币单位），实际为 $amount',
    );
  }
}

/// 校验可空金额（跨币种转账的转入金额）。
void checkNullableAmount(int? amount, {required String field}) {
  if (amount != null) checkAmount(amount, field: field);
}

/// 账户期初余额：CREDIT 可为负（信用卡欠款），其余类型非负。
void checkAccountInitialBalance(
  int initialBalance, {
  required String accountType,
  required String field,
}) {
  final ok = accountType == 'CREDIT'
      ? initialBalance >= -kMaxAmount && initialBalance <= kMaxAmount
      : initialBalance >= 0 && initialBalance <= kMaxAmount;
  if (!ok) {
    throw LedgerValidationException(
      accountType == 'CREDIT'
          ? '$field 必须在 -$kMaxAmount..$kMaxAmount 之间（最小货币单位），实际为 $initialBalance'
          : '$field 必须在 0..$kMaxAmount 之间（最小货币单位），实际为 $initialBalance',
    );
  }
}

/// 信用卡额度：可空、正金额，且仅 CREDIT 账户可设置（SHARE-30 资产阶段 1）。
void checkCreditLimit(
  int? creditLimit, {
  required String accountType,
  required String field,
}) {
  if (creditLimit == null) return;
  if (accountType != 'CREDIT') {
    throw LedgerValidationException('$field 仅 CREDIT 账户可设置');
  }
  if (creditLimit <= 0 || creditLimit > kMaxAmount) {
    throw LedgerValidationException(
      '$field 必须为正金额（最小货币单位），实际为 $creditLimit',
    );
  }
}

/// 校验文本长度（按码点）。
void checkTextLength(String value, int max, {required String field}) {
  final length = codePointLength(value);
  if (length > max) {
    throw LedgerValidationException('$field 最长 $max 个字符，实际为 $length');
  }
}

/// 校验可空文本长度（按码点）。
void checkNullableTextLength(
  String? value,
  int max, {
  required String field,
}) {
  if (value != null) checkTextLength(value, max, field: field);
}

/// 校验枚举值在白名单内。
void checkInSet<T>(T value, Set<T> allowed, {required String field}) {
  if (!allowed.contains(value)) {
    throw LedgerValidationException('$field 不在允许取值内：$value');
  }
}

/// 校验时区偏移（分钟）：-720..840，与服务端 `chk_tx_tz` 一致。
void checkTzOffset(int? tzOffsetMin) {
  if (tzOffsetMin != null && (tzOffsetMin < -720 || tzOffsetMin > 840)) {
    throw LedgerValidationException('tzOffsetMin 必须在 -720..840 之间');
  }
}

/// 校验账单形态，与服务端 `chk_tx_shape` 一致：
/// 转账必须有转入账户、转入账户不同于转出账户、且无分类；收支不得有转入账户与转入金额。
void checkTransactionShape({
  required int txType,
  required String accountId,
  required String? toAccountId,
  required String? categoryId,
  required int? toAmount,
}) {
  if (txType == TxType.transfer) {
    if (toAccountId == null) {
      throw LedgerValidationException('转账必须指定转入账户');
    }
    if (toAccountId == accountId) {
      throw LedgerValidationException('转入账户不能与转出账户相同');
    }
    if (categoryId != null) {
      throw LedgerValidationException('转账不能指定分类');
    }
  } else {
    if (toAccountId != null) {
      throw LedgerValidationException('非转账账单不能指定转入账户');
    }
    if (toAmount != null) {
      throw LedgerValidationException('非转账账单不能指定转入金额');
    }
  }
}
