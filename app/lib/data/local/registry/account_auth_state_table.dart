import 'package:drift/drift.dart';

/// 账号级认证暂停状态（纯本地，落目录库）。
///
/// 对应 `05-error-handling.md` §2：`AUTH_REQUIRED` 为账号级暂停，
/// 重启不丢失；重新登录成功后清除。
@DataClassName('AccountAuthState')
class AccountAuthStates extends Table {
  TextColumn get userId => text()();
  BoolColumn get authRequired => boolean().withDefault(const Constant(false))();
  IntColumn get pausedAtMs => integer().nullable()();

  @override
  Set<Column> get primaryKey => {userId};
}
