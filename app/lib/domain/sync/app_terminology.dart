/// SHARE-16 零技术术语上线文案映射与边界提示工具。
///
/// 严格禁用词（用户可见文本绝不出现）：
/// `sync_epoch`、`PRE_RESTORE_GUARD`、`Soft/Hard Reset`、`REJECTED`、`CURSOR_AHEAD`、
/// `409`、`403`、`Epoch`、`游标`、`熔断`、`毒丸`、`base_version`、`UUID`。
library;

import '../ledger/ledger_rules.dart';
import '../ledger/money.dart';
import 'pause_reason.dart';
import 'sync_models.dart';

/// 账户类型中文名。
String accountTypeLabel(String type) {
  switch (type) {
    case 'CASH':
      return '现金';
    case 'DEBIT':
      return '储蓄卡';
    case 'CREDIT':
      return '信用卡';
    case 'EWALLET':
      return '电子钱包';
    case 'INVEST':
      return '投资账户';
    default:
      return '其他账户';
  }
}

/// 账单类型中文名。
String txTypeLabel(int txType) {
  switch (txType) {
    case TxType.expense:
      return '支出';
    case TxType.income:
      return '收入';
    case TxType.transfer:
      return '转账';
    default:
      return '记账';
  }
}

/// 角色中文名。
String roleLabel(String role) {
  return role == BookRole.owner ? '所有者' : '可编辑';
}

/// 云端快照触发类型中文名（绝不暴露 `PRE_RESTORE_GUARD` 等词）。
String snapshotTriggerLabel(String triggerType) {
  switch (triggerType) {
    case 'AUTO_DAILY':
      return '每日自动备份';
    case 'MANUAL':
      return '手动备份';
    case 'PRE_RESTORE_GUARD':
      return '还原前自动备份';
    case 'CLIENT_UPLOAD':
      return '本机上传备份';
    default:
      return '云端备份';
  }
}

/// 权限原因文案：用于可编辑成员置灰入口旁解释。
const String kOwnerOnlyReasonText = '只有账本所有者可以管理账本、账户、分类与成员';

/// 被移出 / 账本停共享的独立权限结果文案（`v1-21` / `v1-15`）。
String readOnlyReasonCopy({
  required String bookName,
  required String? pauseReason,
  required String membershipStatus,
  String? removedByName,
  int? removedAtMs,
}) {
  final actor = (removedByName != null && removedByName.trim().isNotEmpty)
      ? removedByName.trim()
      : '账本所有者';
  final timeText = removedAtMs != null ? formatDateTimeShort(removedAtMs) : '';
  if (pauseReason == PauseReason.inviteNotAccepted ||
      membershipStatus == MembershipStatus.invited) {
    return '请先接受邀请后再同步「$bookName」';
  }
  if (membershipStatus == MembershipStatus.left) {
    final when = timeText.isEmpty ? '' : '（$timeText）';
    return '你已退出「$bookName」$when；本机保留了一份只读副本，之后不再同步，也不能修改';
  }
  if (pauseReason == PauseReason.notAMember) {
    return '「$bookName」已停止共享或已被删除；本机保留了一份只读副本，你的记录没有丢（未上传修改已收进「待处理」供导出）';
  }
  return '你已被 $actor 移出「$bookName」；本机保留了一份只读副本，你的记录没有丢（未上传修改已收进「待处理」供导出）';
}

/// 账本被恢复后的重连标题文案（`v1-17`）。
String epochMismatchHeadline(EpochChange? change, String bookName) {
  final actor = change?.changedByDisplayName;
  final when = change?.changedAtMs;
  if (actor != null && actor.isNotEmpty && when != null) {
    return '「$bookName」已被 $actor 恢复到 ${formatMonthDayTime(when)} 的状态';
  }
  if (actor != null && actor.isNotEmpty) {
    return '「$bookName」已被 $actor 恢复到历史备份';
  }
  return '「$bookName」已被所有者恢复到历史备份';
}

/// 403 / 邀请码 / 业务接口异常的零术语中文提示。
String humanizeApiError(String code, String fallbackMessage) {
  switch (code) {
    case 'USERNAME_TAKEN':
      return '这个账号已经被注册了，请换一个账号或直接登录';
    case 'INVALID_CREDENTIALS':
      return '账号或密码不正确，请检查后再试';
    case 'INVITE_NOT_FOUND':
      return '没有找到这个邀请码，请核对后再输入';
    case 'INVITE_REVOKED':
      return '这个邀请码已经作废了，请向账本所有者重新索取';
    case 'INVITE_EXPIRED':
      return '这个邀请码已超过有效期，请向账本所有者重新获取';
    case 'INVITE_EXHAUSTED':
      return '这个邀请码已经被使用过了';
    case 'ALREADY_MEMBER':
      return '你已经是这本账本的成员了';
    case 'QUOTA_EXCEEDED':
      return '共享成员或账本数量已达上限';
    case 'MEMBER_REMOVED':
    case 'NOT_A_MEMBER':
      return '你已不在该账本中，本机已保留只读副本';
    case 'FORBIDDEN_ROLE':
      return '只有账本所有者可以执行此操作';
    case 'BOOK_NOT_FOUND':
      return '这本账本已不存在或已被删除';
    case 'CONFLICT_SET_CHANGED':
      return '这笔账单刚刚又被修改了，请刷新后重新确认';
    case 'BOOK_ID_TAKEN':
      return '账本编号与云端已有账本冲突，请更换一本新建';
    case 'CLIENT_TOO_OLD':
      return '当前版本较旧，已暂停云端同步以防格式不兼容；本机记账仍可正常使用';
    case 'AUTH_REQUIRED':
    case 'UNAUTHORIZED':
      return '登录已过期，请重新登录；全部账本已暂停自动同步，本地未同步账单已安全保留';
    case 'TRANSFER_ALREADY_PENDING':
      return '这本账本已经有一个待确认的转让请求';
    case 'TRANSFER_NOT_FOUND':
    case 'TRANSFER_NOT_PENDING':
    case 'TRANSFER_STALE':
      return '这个转让请求已失效或已处理';
    case 'NETWORK':
      return '当前网络连接不太顺畅，本机记账已安全保存，稍后会自动同步';
    case 'RATE_LIMITED':
    case 'UNAVAILABLE':
      return '云端服务暂时忙碌，本机记账已安全保留，稍后会自动重试';
    default:
      if (fallbackMessage.trim().isNotEmpty &&
          !containsForbiddenTechnicalTerm(fallbackMessage)) {
        return fallbackMessage;
      }
      return '操作未能完成，本机数据均已安全保留，请稍后再试';
  }
}

/// 冲突字段名中文标签。
String conflictFieldLabel(String wireField) {
  switch (wireField) {
    case 'amount':
      return '金额';
    case 'to_amount':
      return '转入金额';
    case 'tx_type':
      return '类型';
    case 'account_id':
      return '账户';
    case 'to_account_id':
      return '转入账户';
    case 'category_id':
      return '分类';
    case 'occurred_at':
      return '记账时间';
    case 'note':
      return '备注';
    case 'is_deleted':
      return '删除状态';
    case 'name':
      return '名称';
    case 'currency':
      return '币种';
    case 'account_type':
      return '账户类型';
    case 'initial_balance':
      return '期初余额';
    case 'include_in_net':
      return '计入净资产';
    case 'parent_id':
      return '上级分类';
    default:
      return wireField;
  }
}

/// 无法同步原因文案（`v1-19`）。
String rejectedReasonTitle(String? detail, String entity) {
  if (entity == 'accounts' || entity == 'categories' || entity == 'books') {
    return '你没有权限新增或修改账户与分类，这条改动无法上传到共享账本（其他日常记账不受影响）';
  }
  final text = detail ?? '';
  if (text.contains('10000000000000') || text.contains('amount')) {
    return '单笔金额不能超过上限（最高支持千亿级最小单位），请核对是否多输了几位数字';
  }
  if (text.contains('parent') || text.contains('account') || text.contains('category')) {
    return '原关联的账户或分类已被账本所有者删除。请为这笔账单重新选择一个账户或分类，金额和备注都完好保留';
  }
  return '这条记录的内容未通过核对，已单独放在这里等你修改，不影响其他账单同步';
}

/// 回归检测用：确认用户可见文本不包含内部技术术语。
bool containsForbiddenTechnicalTerm(String text) {
  final lower = text.toLowerCase();
  const forbidden = [
    'sync_epoch',
    'pre_restore_guard',
    'soft reset',
    'hard reset',
    'soft/hard reset',
    'rejected',
    'cursor_ahead',
    'cursor_expired',
    'epoch_mismatch',
    'base_version',
    '409',
    '403',
    'epoch',
    '游标',
    '熔断',
    '毒丸',
  ];
  return forbidden.any(lower.contains);
}
