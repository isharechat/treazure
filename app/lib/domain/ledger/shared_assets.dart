/// 账户级显式共享资产的只读领域模型与隔离边界。
///
/// 安全与隐私硬规则：
/// 1. 严禁从共享账本（`RemoteBook` / `BookEntry`）或账单创建者（`createdByName`）
///    推断成员的公开账户；
/// 2. 只有携带 `isExplicitlyShared == true` 且 `ownerUserId` 匹配的显式授权账户，
///    才允许进入他人共享视图与汇总；
/// 3. 金额全程使用整数最小货币单位，按币种独立汇总，严禁跨币种直接相加或伪造汇率。
library;

/// 单条由成员显式共享的只读账户视图。
class SharedAssetAccount {
  const SharedAssetAccount({
    required this.id,
    required this.ownerUserId,
    required this.name,
    required this.accountType,
    required this.currency,
    required this.balance,
    required this.initialBalance,
    this.includeInNet = true,
    this.isExplicitlyShared = false,
  });

  final String id;
  final String ownerUserId;
  final String name;

  /// CASH / DEBIT / CREDIT / EWALLET / INVEST。
  final String accountType;

  final String currency;

  /// 实时余额（最小货币单位整数）。
  final int balance;

  /// 期初余额（最小货币单位整数）。
  final int initialBalance;

  final bool includeInNet;

  /// 显式账户级共享授权标记；为 false 的私有账户严禁被读路径返回或计入汇总。
  final bool isExplicitlyShared;
}

/// 参与资产共享的成员及其账户集合（读路径会强制过滤私有账户）。
class SharedAssetMember {
  const SharedAssetMember({
    required this.userId,
    required this.displayName,
    this.accounts = const [],
  });

  final String userId;
  final String displayName;

  /// 原始传入列表；外部读取必须使用 [sharedAccounts]，严禁直接遍历本字段。
  final List<SharedAssetAccount> accounts;

  /// 经所有权与显式共享标记双重过滤后的安全只读账户列表。
  List<SharedAssetAccount> get sharedAccounts => List<SharedAssetAccount>.unmodifiable(
    accounts.where(
      (a) => a.ownerUserId == userId && a.isExplicitlyShared,
    ),
  );
}

/// 按币种分组的整数资产汇总结果（绝不跨币种相加）。
class SharedAssetsSummary {
  const SharedAssetsSummary({
    required this.netByCurrency,
    required this.assetsByCurrency,
    required this.liabilitiesByCurrency,
  });

  final Map<String, int> netByCurrency;
  final Map<String, int> assetsByCurrency;
  final Map<String, int> liabilitiesByCurrency;
}

/// 资产页显式共享数据源（默认空实现：生产无后端账户级授权契约时零假数据、零推断；
/// 当 [isBackendAuthorized] 为 false 时显式 fail closed，即使传入非空 fixtures 也不暴露任何成员或金额）。
class SharedAssetsFeed {
  const SharedAssetsFeed({
    List<SharedAssetMember> members = const [],
    this.isBackendAuthorized = false,
  }) : _rawMembers = members;

  const SharedAssetsFeed.empty()
    : _rawMembers = const [],
      isBackendAuthorized = false;

  final List<SharedAssetMember> _rawMembers;

  /// 服务端账户级共享授权契约是否已就绪；为 false 时严格 fail closed，不暴露任何成员、账户或金额。
  final bool isBackendAuthorized;

  /// 经后端授权门禁保护的成员列表；未授权时始终返回空列表。
  List<SharedAssetMember> get members => isBackendAuthorized
      ? List<SharedAssetMember>.unmodifiable(_rawMembers)
      : const <SharedAssetMember>[];

  SharedAssetMember? memberById(String? userId) {
    if (!isBackendAuthorized || userId == null) return null;
    for (final m in _rawMembers) {
      if (m.userId == userId) return m;
    }
    return null;
  }

  /// 严格按后端授权、`userId` 与 `isExplicitlyShared == true` 三重守卫读取某成员已共享账户。
  List<SharedAssetAccount> sharedAccountsOf(String userId) {
    if (!isBackendAuthorized) return const [];
    final member = memberById(userId);
    if (member == null) return const [];
    return member.sharedAccounts;
  }

  /// 对单组账户按币种计算净资产、总资产与总负债（仅计入 `includeInNet == true`）。
  static SharedAssetsSummary summarize(Iterable<SharedAssetAccount> accounts) {
    final net = <String, int>{};
    final assets = <String, int>{};
    final liabilities = <String, int>{};
    for (final acc in accounts) {
      if (!acc.includeInNet) continue;
      net[acc.currency] = (net[acc.currency] ?? 0) + acc.balance;
      if (acc.balance >= 0) {
        assets[acc.currency] = (assets[acc.currency] ?? 0) + acc.balance;
      } else {
        liabilities[acc.currency] =
            (liabilities[acc.currency] ?? 0) + (-acc.balance);
      }
    }
    return SharedAssetsSummary(
      netByCurrency: Map<String, int>.unmodifiable(net),
      assetsByCurrency: Map<String, int>.unmodifiable(assets),
      liabilitiesByCurrency: Map<String, int>.unmodifiable(liabilities),
    );
  }
}
