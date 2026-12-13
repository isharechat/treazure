import 'package:flutter_test/flutter_test.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/ledger/money.dart';
import 'package:treazure/domain/sync/app_terminology.dart';
import 'package:treazure/domain/sync/pause_reason.dart';
import 'package:treazure/domain/sync/sync_models.dart';

void main() {
  group('纯整数金额格式化与输入解析', () {
    test('parseMinorUnitsInput 全程整数解析，禁止 double 精度漂移', () {
      expect(parseMinorUnitsInput('0.01', currency: 'CNY'), 1);
      expect(parseMinorUnitsInput('19.99', currency: 'CNY'), 1999);
      expect(parseMinorUnitsInput('99999999999.99', currency: 'CNY'), 9999999999999);
      expect(parseMinorUnitsInput('9999999999999', currency: 'JPY'), 9999999999999);
      expect(parseMinorUnitsInput('12.3', currency: 'JPY'), isNull);
      expect(parseMinorUnitsInput('12.345', currency: 'CNY'), isNull);
      expect(parseMinorUnitsInput('', currency: 'CNY'), isNull);
    });

    test('formatMoney 支持 13 位多币种且不截断', () {
      expect(formatMoney(1234, currency: 'CNY'), '¥ 12.34');
      expect(formatMoney(9999999999999, currency: 'CNY'), '¥ 99,999,999,999.99');
      expect(formatMoney(9999999999999, currency: 'JPY'), 'JP¥ 9,999,999,999,999');
      expect(formatMoney(-500, currency: 'USD'), '-USD 5.00'.replaceFirst('USD', '\$'));
      expect(formatMoney(500, currency: 'CNY', signed: true), '+¥ 5.00');
    });

    test('integerPercent 纯整数百分比边界', () {
      expect(integerPercent(0, 100), 0);
      expect(integerPercent(25, 100), 25);
      expect(integerPercent(1, 0), 0);
      expect(integerPercent(200, 100), 100);
    });

    test('localDateKey 按账单自带 tzOffsetMin 分组', () {
      // 2026-12-13T23:30:00Z + 480min (+08:00) -> 2026-12-14 07:30
      final utcMs = DateTime.utc(2026, 12, 13, 23, 30).millisecondsSinceEpoch;
      expect(localDateKey(utcMs, 480), '2026-12-14');
      expect(localDateKey(utcMs, -300), '2026-12-13');
    });
  });

  group('零技术术语文案矩阵校验', () {
    test('所有状态与错误映射均不含内部技术术语', () {
      final samples = <String>[
        readOnlyReasonCopy(
          bookName: '家庭账本',
          pauseReason: PauseReason.memberRemoved,
          membershipStatus: MembershipStatus.removed,
          removedByName: '小林',
          removedAtMs: 1734000000000,
        ),
        readOnlyReasonCopy(
          bookName: '家庭账本',
          pauseReason: PauseReason.notAMember,
          membershipStatus: MembershipStatus.removed,
        ),
        readOnlyReasonCopy(
          bookName: '合租账本',
          pauseReason: PauseReason.inviteNotAccepted,
          membershipStatus: MembershipStatus.invited,
        ),
        epochMismatchHeadline(
          const EpochChange(
            reason: 'RESTORE',
            changedByDisplayName: '小林',
            changedAtMs: 1734000000000,
          ),
          '家庭账本',
        ),
        snapshotTriggerLabel('AUTO_DAILY'),
        snapshotTriggerLabel('MANUAL'),
        snapshotTriggerLabel('PRE_RESTORE_GUARD'),
        snapshotTriggerLabel('CLIENT_UPLOAD'),
        rejectedReasonTitle('amount', 'transactions'),
        rejectedReasonTitle('missing parent', 'transactions'),
        rejectedReasonTitle('forbidden', 'accounts'),
        for (final code in const [
          'USERNAME_TAKEN',
          'INVALID_CREDENTIALS',
          'INVITE_NOT_FOUND',
          'INVITE_REVOKED',
          'INVITE_EXPIRED',
          'INVITE_EXHAUSTED',
          'ALREADY_MEMBER',
          'QUOTA_EXCEEDED',
          'MEMBER_REMOVED',
          'NOT_A_MEMBER',
          'FORBIDDEN_ROLE',
          'BOOK_NOT_FOUND',
          'CONFLICT_SET_CHANGED',
          'BOOK_ID_TAKEN',
          'CLIENT_TOO_OLD',
          'AUTH_REQUIRED',
          'NETWORK',
          'RATE_LIMITED',
          'UNAVAILABLE',
        ])
          humanizeApiError(code, 'fallback'),
      ];

      for (final text in samples) {
        expect(
          containsForbiddenTechnicalTerm(text),
          isFalse,
          reason: '检测到禁止透出的技术术语：$text',
        );
      }
    });
  });
}
