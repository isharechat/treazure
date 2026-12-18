/// 纯整数货币格式化、输入解析与默认种子分类定义。
///
/// 硬规则：金额全链路使用 `int`（ISO 4217 最小货币单位），禁止 `double`。
library;

import 'package:flutter/widgets.dart';

import 'ledger_rules.dart';
import '../seed/seed_categories.dart';

/// 货币规格（纯整数小数位与符号）。
class CurrencySpec {
  const CurrencySpec({
    required this.code,
    required this.symbol,
    required this.decimals,
    required this.label,
  });

  final String code;
  final String symbol;
  final int decimals;
  final String label;

  /// 10^decimals 的整数倍率（0 位为 1，2 位为 100）。
  int get minorFactor {
    var factor = 1;
    for (var i = 0; i < decimals; i++) {
      factor *= 10;
    }
    return factor;
  }
}

const Map<String, CurrencySpec> kSupportedCurrencies = {
  'CNY': CurrencySpec(code: 'CNY', symbol: '¥', decimals: 2, label: '人民币 CNY'),
  'USD': CurrencySpec(code: 'USD', symbol: '\$', decimals: 2, label: '美元 USD'),
  'JPY': CurrencySpec(code: 'JPY', symbol: 'JP¥', decimals: 0, label: '日元 JPY'),
  'HKD': CurrencySpec(code: 'HKD', symbol: 'HK\$', decimals: 2, label: '港币 HKD'),
  'EUR': CurrencySpec(code: 'EUR', symbol: '€', decimals: 2, label: '欧元 EUR'),
  'GBP': CurrencySpec(code: 'GBP', symbol: '£', decimals: 2, label: '英镑 GBP'),
  'TWD': CurrencySpec(code: 'TWD', symbol: 'NT\$', decimals: 2, label: '新台币 TWD'),
  'SGD': CurrencySpec(code: 'SGD', symbol: 'S\$', decimals: 2, label: '新加坡元 SGD'),
  'KRW': CurrencySpec(code: 'KRW', symbol: '₩', decimals: 0, label: '韩元 KRW'),
};

CurrencySpec currencySpecOf(String currency) {
  final upper = currency.trim().toUpperCase();
  return kSupportedCurrencies[upper] ??
      CurrencySpec(
        code: upper.isEmpty ? 'CNY' : upper,
        symbol: upper.isEmpty ? '¥' : upper,
        decimals: 2,
        label: upper,
      );
}

/// 用纯整数把最小货币单位格式化为千分位数字串（不含币种符号）。
String formatMinorDigits(int minorUnits, {String currency = 'CNY'}) {
  final spec = currencySpecOf(currency);
  final negative = minorUnits < 0;
  final abs = minorUnits.abs();
  final factor = spec.minorFactor;
  final whole = abs ~/ factor;
  final wholeText = _addThousandsSeparator(whole.toString());

  if (spec.decimals == 0) {
    return negative ? '-$wholeText' : wholeText;
  }
  final fraction = (abs % factor).toString().padLeft(spec.decimals, '0');
  return '${negative ? '-' : ''}$wholeText.$fraction';
}

/// 格式化带符号与币种符号的金额文本；符号与数字间保持明确分离，支持纯整数转换。
({String prefix, String digits}) splitFormattedMoney(
  int minorUnits, {
  String currency = 'CNY',
  bool signed = false,
  bool includeSymbol = true,
}) {
  final spec = currencySpecOf(currency);
  final sign = minorUnits < 0 ? '-' : (signed && minorUnits > 0 ? '+' : '');
  final absDigits = formatMinorDigits(minorUnits.abs(), currency: currency);
  final prefix = includeSymbol ? '$sign${spec.symbol}' : sign;
  return (prefix: prefix, digits: absDigits);
}

String formatMoney(
  int minorUnits, {
  String currency = 'CNY',
  bool signed = false,
  bool includeSymbol = true,
}) {
  final parts = splitFormattedMoney(
    minorUnits,
    currency: currency,
    signed: signed,
    includeSymbol: includeSymbol,
  );
  if (parts.prefix.isEmpty) return parts.digits;
  return '${parts.prefix} ${parts.digits}';
}

/// 把用户键盘输入字符串（例如 `"12.34"` 或 `"9999999999999"`）解析为最小货币单位整数。
///
/// 全程纯整数解析，不使用 `double`。返回 null 表示空输入或格式非法；超过 [kMaxAmount]
/// 也会返回具体解析值以便 UI 高亮超限提示，或由校验函数拦截。
int? parseMinorUnitsInput(String raw, {String currency = 'CNY'}) {
  final cleaned = raw.trim().replaceAll(',', '');
  if (cleaned.isEmpty || cleaned == '.') return null;

  final spec = currencySpecOf(currency);
  final parts = cleaned.split('.');
  if (parts.length > 2) return null;

  final wholePart = parts[0].isEmpty ? '0' : parts[0];
  if (!RegExp(r'^\d+$').hasMatch(wholePart)) return null;

  final fracPart = parts.length == 2 ? parts[1] : '';
  if (fracPart.isNotEmpty && !RegExp(r'^\d+$').hasMatch(fracPart)) {
    return null;
  }
  if (spec.decimals == 0 && fracPart.isNotEmpty) {
    return null;
  }
  if (fracPart.length > spec.decimals) {
    return null;
  }

  final whole = int.tryParse(wholePart);
  if (whole == null) return null;

  final paddedFrac = fracPart.padRight(spec.decimals, '0');
  final frac = paddedFrac.isEmpty ? 0 : (int.tryParse(paddedFrac) ?? 0);

  // 用 BigInt 避免溢出后回绕，确认在 int 64 位与业务上限内。
  final total =
      BigInt.from(whole) * BigInt.from(spec.minorFactor) + BigInt.from(frac);
  if (total > BigInt.from(9223372036854775807)) return null;
  return total.toInt();
}

/// 把已有的整数金额转成键盘初始编辑字符串（无千分位、去尾随无意义小数）。
String minorUnitsToEditableString(int minorUnits, {String currency = 'CNY'}) {
  final spec = currencySpecOf(currency);
  final abs = minorUnits.abs();
  if (abs == 0) return '0';
  if (spec.decimals == 0) return abs.toString();
  final factor = spec.minorFactor;
  final whole = abs ~/ factor;
  final frac = abs % factor;
  if (frac == 0) return whole.toString();
  final fracStr = frac.toString().padLeft(spec.decimals, '0');
  final trimmed = fracStr.replaceFirst(RegExp(r'0+$'), '');
  return '$whole.$trimmed';
}

/// 纯整数算式求值：支持 `+` 与 `-` 连续运算（禁用 `double`），用于记一笔贴纸键盘。
///
/// 例如 `"38+12.5-5"`（CNY）返回 `4550`；空串或非法格式返回 null。
int? evaluateAmountExpression(String rawExpr, {String currency = 'CNY'}) {
  final cleaned = rawExpr.replaceAll(',', '').trim();
  if (cleaned.isEmpty) return null;

  // 若是纯数字直接走 parseMinorUnitsInput
  if (!cleaned.contains('+') && !cleaned.contains('-')) {
    return parseMinorUnitsInput(cleaned, currency: currency);
  }

  // 逐 token 解析，不允许连续运算符或尾随运算符未闭合时直接报错（末尾允许先截断展示）
  final tokens = <String>[];
  final ops = <String>[];
  var current = StringBuffer();
  for (var i = 0; i < cleaned.length; i++) {
    final ch = cleaned[i];
    if (ch == '+' || ch == '-') {
      final part = current.toString();
      if (part.isEmpty) return null;
      tokens.add(part);
      ops.add(ch);
      current = StringBuffer();
    } else {
      current.write(ch);
    }
  }
  final tail = current.toString();
  if (tail.isNotEmpty) {
    tokens.add(tail);
  }
  if (tokens.isEmpty) return null;

  final first = parseMinorUnitsInput(tokens.first, currency: currency);
  if (first == null) return null;
  var acc = BigInt.from(first);

  for (var i = 0; i < ops.length; i++) {
    if (i + 1 >= tokens.length) {
      // 末尾悬空运算符，按已输入部分求值或提示无效；记一笔完成时若末尾是运算符则忽略最后一个运算符
      break;
    }
    final operand = parseMinorUnitsInput(tokens[i + 1], currency: currency);
    if (operand == null) return null;
    if (ops[i] == '+') {
      acc += BigInt.from(operand);
    } else {
      acc -= BigInt.from(operand);
    }
  }
  if (acc > BigInt.from(9223372036854775807) ||
      acc < BigInt.from(-9223372036854775807)) {
    return null;
  }
  return acc.toInt();
}

/// 纯整数定点计算跨币种参考汇率（如 `1 CNY ≈ 21.35 JPY`），禁用浮点。
String formatExchangeRatio(
  int fromMinor,
  String fromCurrency,
  int toMinor,
  String toCurrency,
) {
  if (fromMinor <= 0 || toMinor <= 0) {
    return '⇄ 请输入双方金额';
  }
  final fromSpec = currencySpecOf(fromCurrency);
  final toSpec = currencySpecOf(toCurrency);
  // ratio = (toMinor / toFactor) / (fromMinor / fromFactor)
  // 放大 100 倍保留两位小数（纯 BigInt）
  final numerator =
      BigInt.from(toMinor) * BigInt.from(fromSpec.minorFactor) * BigInt.from(100);
  final denominator = BigInt.from(fromMinor) * BigInt.from(toSpec.minorFactor);
  if (denominator == BigInt.zero) return '⇄ 请输入双方金额';
  final scaled = (numerator + denominator ~/ BigInt.two) ~/ denominator;
  final whole = scaled ~/ BigInt.from(100);
  final frac = (scaled % BigInt.from(100)).toString().padLeft(2, '0');
  return '⇄ 1 ${fromSpec.code} ≈ $whole.$frac ${toSpec.code}';
}

/// 纯整数百分比（0..100），避免浮点除法。
int integerPercent(int part, int total) {
  if (total <= 0 || part <= 0) return 0;
  final pct = (part * 100) ~/ total;
  return pct.clamp(0, 100);
}

/// 按本地时区偏移分组日历键（YYYY-MM-DD）。
String localDateKey(int utcMs, int? tzOffsetMin) {
  final offset = tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes;
  final local = DateTime.fromMillisecondsSinceEpoch(
    utcMs + offset * 60 * 1000,
    isUtc: true,
  );
  final y = local.year.toString().padLeft(4, '0');
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String formatDateTimeShort(int utcMs, {int? tzOffsetMin}) {
  final offset = tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes;
  final local = DateTime.fromMillisecondsSinceEpoch(
    utcMs + offset * 60 * 1000,
    isUtc: true,
  );
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '${local.year}年$m月$d日 $hh:$mm';
}

String formatMonthDayTime(int utcMs, {int? tzOffsetMin}) {
  final offset = tzOffsetMin ?? DateTime.now().timeZoneOffset.inMinutes;
  final local = DateTime.fromMillisecondsSinceEpoch(
    utcMs + offset * 60 * 1000,
    isUtc: true,
  );
  final m = local.month.toString().padLeft(2, '0');
  final d = local.day.toString().padLeft(2, '0');
  final hh = local.hour.toString().padLeft(2, '0');
  final mm = local.minute.toString().padLeft(2, '0');
  return '$m月$d日 $hh:$mm';
}

String formatDayHeader(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return dateKey;

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(y, m, d);
  final diff = today.difference(target).inDays;
  final base = '$m月$d日';
  if (diff == 0) return '今天 · $base';
  if (diff == 1) return '昨天 · $base';
  return '$y年$base';
}

/// 带中文周几的日期分组头（如 `今天 · 12月11日 周五`）。
String formatDayHeaderWithWeekday(String dateKey) {
  final parts = dateKey.split('-');
  if (parts.length != 3) return dateKey;
  final y = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  final d = int.tryParse(parts[2]);
  if (y == null || m == null || d == null) return dateKey;
  const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  final target = DateTime(y, m, d);
  final wd = weekdays[target.weekday - 1];
  // 正式稿分组表头不带年份（如「12月16日 周三」），仅跨年时保留年份。
  final dayLabel =
      y == DateTime.now().year ? '$m月$d日' : formatDayHeader(dateKey);
  return '$dayLabel $wd';
}

String _addThousandsSeparator(String digits) {
  final buf = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final posFromRight = digits.length - i;
    if (i > 0 && posFromRight % 3 == 0) {
      buf.write(',');
    }
    buf.write(digits[i]);
  }
  return buf.toString();
}

/// 建账设备的默认两级分类种子（仅在创建新账本时生成一次）。
const List<SeedCategorySpec> kDefaultBookSeedCategories = [
  SeedCategorySpec(
    seedKey: 'expense:food',
    name: '餐饮美食',
    txType: CategoryTxType.expense,
    icon: 'restaurant',
    colorHex: '#FFC233',
    sortOrder: 10,
  ),
  SeedCategorySpec(
    seedKey: 'expense:food.meal',
    name: '正餐',
    txType: CategoryTxType.expense,
    icon: 'lunch_dining',
    colorHex: '#FFC233',
    parentSeedKey: 'expense:food',
    sortOrder: 11,
  ),
  SeedCategorySpec(
    seedKey: 'expense:food.coffee',
    name: '咖啡茶饮',
    txType: CategoryTxType.expense,
    icon: 'local_cafe',
    colorHex: '#FFF8C8',
    parentSeedKey: 'expense:food',
    sortOrder: 12,
  ),
  SeedCategorySpec(
    seedKey: 'expense:food.snack',
    name: '水果零食',
    txType: CategoryTxType.expense,
    icon: 'icecream',
    colorHex: '#F4978E',
    parentSeedKey: 'expense:food',
    sortOrder: 13,
  ),
  SeedCategorySpec(
    seedKey: 'expense:food.grocery',
    name: '买菜生鲜',
    txType: CategoryTxType.expense,
    icon: 'local_grocery_store',
    colorHex: '#A3E496',
    parentSeedKey: 'expense:food',
    sortOrder: 14,
  ),
  SeedCategorySpec(
    seedKey: 'expense:transport',
    name: '交通出行',
    txType: CategoryTxType.expense,
    icon: 'directions_subway',
    colorHex: '#248EA6',
    sortOrder: 20,
  ),
  SeedCategorySpec(
    seedKey: 'expense:transport.subway',
    name: '地铁公交',
    txType: CategoryTxType.expense,
    icon: 'directions_subway',
    colorHex: '#248EA6',
    parentSeedKey: 'expense:transport',
    sortOrder: 21,
  ),
  SeedCategorySpec(
    seedKey: 'expense:transport.taxi',
    name: '打车',
    txType: CategoryTxType.expense,
    icon: 'local_taxi',
    colorHex: '#FFF8C8',
    parentSeedKey: 'expense:transport',
    sortOrder: 22,
  ),
  SeedCategorySpec(
    seedKey: 'expense:transport.rail',
    name: '高铁机票',
    txType: CategoryTxType.expense,
    icon: 'train',
    colorHex: '#A799F5',
    parentSeedKey: 'expense:transport',
    sortOrder: 23,
  ),
  SeedCategorySpec(
    seedKey: 'expense:shopping',
    name: '购物消费',
    txType: CategoryTxType.expense,
    icon: 'shopping_bag',
    colorHex: '#F4978E',
    sortOrder: 30,
  ),
  SeedCategorySpec(
    seedKey: 'expense:shopping.clothes',
    name: '服饰穿搭',
    txType: CategoryTxType.expense,
    icon: 'checkroom',
    colorHex: '#F4978E',
    parentSeedKey: 'expense:shopping',
    sortOrder: 31,
  ),
  SeedCategorySpec(
    seedKey: 'expense:shopping.digital',
    name: '数码配件',
    txType: CategoryTxType.expense,
    icon: 'devices',
    colorHex: '#A799F5',
    parentSeedKey: 'expense:shopping',
    sortOrder: 32,
  ),
  SeedCategorySpec(
    seedKey: 'expense:daily',
    name: '居家生活',
    txType: CategoryTxType.expense,
    icon: 'home',
    colorHex: '#A799F5',
    sortOrder: 40,
  ),
  SeedCategorySpec(
    seedKey: 'expense:daily.groceries',
    name: '日用百货',
    txType: CategoryTxType.expense,
    icon: 'shopping_bag',
    colorHex: '#A799F5',
    parentSeedKey: 'expense:daily',
    sortOrder: 41,
  ),
  SeedCategorySpec(
    seedKey: 'expense:daily.utility',
    name: '水电燃气',
    txType: CategoryTxType.expense,
    icon: 'bolt',
    colorHex: '#FFF8C8',
    parentSeedKey: 'expense:daily',
    sortOrder: 42,
  ),
  SeedCategorySpec(
    seedKey: 'expense:daily.pets',
    name: '宠物猫粮',
    txType: CategoryTxType.expense,
    icon: 'pets',
    colorHex: '#F4978E',
    parentSeedKey: 'expense:daily',
    sortOrder: 43,
  ),
  SeedCategorySpec(
    seedKey: 'expense:leisure',
    name: '休闲娱乐',
    txType: CategoryTxType.expense,
    icon: 'sports_esports',
    colorHex: '#F4978E',
    sortOrder: 50,
  ),
  SeedCategorySpec(
    seedKey: 'expense:leisure.movie',
    name: '电影演出',
    txType: CategoryTxType.expense,
    icon: 'movie',
    colorHex: '#A799F5',
    parentSeedKey: 'expense:leisure',
    sortOrder: 51,
  ),
  SeedCategorySpec(
    seedKey: 'expense:medical',
    name: '医疗健康',
    txType: CategoryTxType.expense,
    icon: 'medical_services',
    colorHex: '#A3E496',
    sortOrder: 60,
  ),
  SeedCategorySpec(
    seedKey: 'expense:study',
    name: '学习成长',
    txType: CategoryTxType.expense,
    icon: 'menu_book',
    colorHex: '#FFC233',
    sortOrder: 70,
  ),
  SeedCategorySpec(
    seedKey: 'income:salary',
    name: '工资薪酬',
    txType: CategoryTxType.income,
    icon: 'payments',
    colorHex: '#A3E496',
    sortOrder: 10,
  ),
  SeedCategorySpec(
    seedKey: 'income:bonus',
    name: '奖金补贴',
    txType: CategoryTxType.income,
    icon: 'card_giftcard',
    colorHex: '#A3E496',
    parentSeedKey: 'income:salary',
    sortOrder: 11,
  ),
  SeedCategorySpec(
    seedKey: 'income:other',
    name: '其他收入',
    txType: CategoryTxType.income,
    icon: 'savings',
    colorHex: '#FFF8C8',
    sortOrder: 20,
  ),
];

/// 把图标字符串键映射到 Flutter 图标，不依赖第三方图标包。
IconData categoryIconData(String iconKey) {
  switch (iconKey) {
    case 'restaurant':
    case 'food':
      return const IconData(0xe532, fontFamily: 'MaterialIcons');
    case 'lunch_dining':
      return const IconData(0xe3a8, fontFamily: 'MaterialIcons');
    case 'local_cafe':
      return const IconData(0xe38f, fontFamily: 'MaterialIcons');
    case 'local_grocery_store':
      return const IconData(0xe399, fontFamily: 'MaterialIcons');
    case 'icecream':
      return const IconData(0xe331, fontFamily: 'MaterialIcons');
    case 'home':
      return const IconData(0xe318, fontFamily: 'MaterialIcons');
    case 'shopping_bag':
      return const IconData(0xe59a, fontFamily: 'MaterialIcons');
    case 'checkroom':
      return const IconData(0xe15c, fontFamily: 'MaterialIcons');
    case 'devices':
      return const IconData(0xe1c5, fontFamily: 'MaterialIcons');
    case 'directions_subway':
      return const IconData(0xe1dd, fontFamily: 'MaterialIcons');
    case 'local_taxi':
      return const IconData(0xe3a1, fontFamily: 'MaterialIcons');
    case 'train':
      return const IconData(0xe672, fontFamily: 'MaterialIcons');
    case 'bolt':
      return const IconData(0xe0ef, fontFamily: 'MaterialIcons');
    case 'pets':
      return const IconData(0xe4a1, fontFamily: 'MaterialIcons');
    case 'sports_esports':
      return const IconData(0xe5e6, fontFamily: 'MaterialIcons');
    case 'movie':
      return const IconData(0xe40e, fontFamily: 'MaterialIcons');
    case 'medical_services':
      return const IconData(0xe3cf, fontFamily: 'MaterialIcons');
    case 'menu_book':
      return const IconData(0xe3dd, fontFamily: 'MaterialIcons');
    case 'payments':
      return const IconData(0xe481, fontFamily: 'MaterialIcons');
    case 'card_giftcard':
      return const IconData(0xe13e, fontFamily: 'MaterialIcons');
    case 'savings':
      return const IconData(0xe55d, fontFamily: 'MaterialIcons');
    case 'account_balance_wallet':
    case 'wallet':
      return const IconData(0xe041, fontFamily: 'MaterialIcons');
    case 'more_horiz':
      return const IconData(0xe402, fontFamily: 'MaterialIcons');
    default:
      return const IconData(0xe3b8, fontFamily: 'MaterialIcons');
  }
}

/// 根据分类 hex 或图标键返回糖果色背景，确保圆形徽章有统一手账风格。
Color categoryCandyColor(String? colorHex, [String? iconKey]) {
  if (colorHex != null && colorHex.trim().isNotEmpty) {
    final normalized = colorHex.trim().replaceFirst('#', '');
    if (normalized.length == 6) {
      final parsed = int.tryParse('FF$normalized', radix: 16);
      if (parsed != null) return Color(parsed);
    }
  }
  switch (iconKey) {
    case 'local_cafe':
    case 'bolt':
    case 'local_taxi':
    case 'savings':
      return const Color(0xFFFFF8C8);
    case 'restaurant':
    case 'lunch_dining':
    case 'menu_book':
      return const Color(0xFFFFC233);
    case 'directions_subway':
    case 'train':
      return const Color(0xFF248EA6);
    case 'shopping_bag':
    case 'checkroom':
    case 'sports_esports':
    case 'icecream':
    case 'pets':
      return const Color(0xFFF4978E);
    case 'home':
    case 'devices':
    case 'movie':
      return const Color(0xFFA799F5);
    case 'payments':
    case 'card_giftcard':
    case 'medical_services':
    case 'local_grocery_store':
      return const Color(0xFFA3E496);
    default:
      return const Color(0xFFFFF4BD);
  }
}
