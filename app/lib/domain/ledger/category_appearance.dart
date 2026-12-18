/// 分类外观：共用图标目录、预设色板与集中外观解析。
///
/// 硬规则：
/// - 图标键与颜色 hex 是**持久化契约**：存于 `categories.icon` /
///   `categories.colorHex` 并随 `icon` / `color_hex` 同步字段多端流转。
///   既有键（含别名 `food` / `wallet`）永不改名或删除；未知键回退通用图标，
///   保证旧数据与多端差异不出现空图标。
/// - 图标一律引用 [Icons] 常量（码点随构建校验、与内置字体一致），
///   禁止手写码点——历史上手写码点已大面积错位（如 bolt 渲染成书本）。
/// - 两级外观完全独立：二级不继承一级外观；创建二级时由 UI 预填父级
///   图标/颜色作初值，之后各自独立编辑（负责人拍板，SHARE-32）。
library;

import 'package:flutter/widgets.dart';

import 'package:material_ui/material_ui.dart' show Icons;

/// 图标目录条目：稳定键 + 中文名 + 搜索词 + 图标。
class CategoryIconSpec {
  const CategoryIconSpec({
    required this.key,
    required this.label,
    required this.keywords,
    required this.icon,
  });

  /// 稳定存储键（≤32 字符，见 FieldLength.icon）。既有键禁止改名或删除。
  final String key;

  /// 中文名（选择器内展示并参与搜索）。
  final String label;

  /// 搜索词：中文同义词 / 英文 / 常用拼音，全部小写。
  final List<String> keywords;

  final IconData icon;
}

/// 共用可搜索图标目录：分类编辑器等外观选择器的唯一来源。
const List<CategoryIconSpec> kCategoryIconCatalog = [
  CategoryIconSpec(
    key: 'category',
    label: '通用',
    keywords: ['tongyong', 'default', 'other', '通用', '默认', '其他'],
    icon: Icons.category,
  ),
  CategoryIconSpec(
    key: 'restaurant',
    label: '餐饮美食',
    keywords: ['canyin', 'restaurant', 'food', '吃饭', '餐厅', '美食'],
    icon: Icons.restaurant,
  ),
  CategoryIconSpec(
    key: 'lunch_dining',
    label: '正餐',
    keywords: ['zhengcan', 'lunch', 'dining', '午餐', '晚餐'],
    icon: Icons.lunch_dining,
  ),
  CategoryIconSpec(
    key: 'local_cafe',
    label: '咖啡茶饮',
    keywords: ['kafei', 'coffee', 'cafe', '奶茶', '咖啡', '茶饮'],
    icon: Icons.local_cafe,
  ),
  CategoryIconSpec(
    key: 'local_grocery_store',
    label: '买菜生鲜',
    keywords: ['maicai', 'grocery', 'supermarket', '超市', '生鲜', '买菜'],
    icon: Icons.local_grocery_store,
  ),
  CategoryIconSpec(
    key: 'icecream',
    label: '水果零食',
    keywords: ['shuiguo', 'icecream', 'snack', '水果', '零食', '冰淇淋'],
    icon: Icons.icecream,
  ),
  CategoryIconSpec(
    key: 'home',
    label: '居家生活',
    keywords: ['jujia', 'home', 'house', '家居', '居家', '生活'],
    icon: Icons.home,
  ),
  CategoryIconSpec(
    key: 'shopping_bag',
    label: '购物消费',
    keywords: ['gouwu', 'shopping', 'bag', '购物', '逛街'],
    icon: Icons.shopping_bag,
  ),
  CategoryIconSpec(
    key: 'checkroom',
    label: '服饰穿搭',
    keywords: ['fushi', 'clothes', 'checkroom', '衣服', '服饰', '穿搭'],
    icon: Icons.checkroom,
  ),
  CategoryIconSpec(
    key: 'devices',
    label: '数码配件',
    keywords: ['shuma', 'devices', 'digital', '数码', '手机', '电脑'],
    icon: Icons.devices,
  ),
  CategoryIconSpec(
    key: 'directions_subway',
    label: '地铁公交',
    keywords: ['ditie', 'subway', 'metro', '地铁', '公交', '通勤'],
    icon: Icons.directions_subway,
  ),
  CategoryIconSpec(
    key: 'directions_bus',
    label: '长途汽车',
    keywords: ['changtu', 'bus', '汽车', '客车', '大巴'],
    icon: Icons.directions_bus,
  ),
  CategoryIconSpec(
    key: 'local_taxi',
    label: '打车出行',
    keywords: ['dache', 'taxi', '打车', '出租车', '网约车'],
    icon: Icons.local_taxi,
  ),
  CategoryIconSpec(
    key: 'directions_car',
    label: '自驾停车',
    keywords: ['zijia', 'car', 'parking', '自驾', '停车', '加油'],
    icon: Icons.directions_car,
  ),
  CategoryIconSpec(
    key: 'train',
    label: '高铁火车',
    keywords: ['gaotie', 'train', '高铁', '火车', '铁路'],
    icon: Icons.train,
  ),
  CategoryIconSpec(
    key: 'flight',
    label: '飞机出行',
    keywords: ['feiji', 'flight', '飞机', '机票', '旅行'],
    icon: Icons.flight,
  ),
  CategoryIconSpec(
    key: 'bolt',
    label: '水电燃气',
    keywords: ['shuidian', 'bolt', 'utility', '水电', '燃气', '电费'],
    icon: Icons.bolt,
  ),
  CategoryIconSpec(
    key: 'pets',
    label: '宠物猫粮',
    keywords: ['chongwu', 'pets', 'pet', '宠物', '猫', '狗'],
    icon: Icons.pets,
  ),
  CategoryIconSpec(
    key: 'sports_esports',
    label: '游戏电竞',
    keywords: ['youxi', 'esports', 'game', '游戏', '电竞', '娱乐'],
    icon: Icons.sports_esports,
  ),
  CategoryIconSpec(
    key: 'movie',
    label: '电影演出',
    keywords: ['dianying', 'movie', 'film', '电影', '演出'],
    icon: Icons.movie,
  ),
  CategoryIconSpec(
    key: 'fitness_center',
    label: '运动健身',
    keywords: ['jianshen', 'fitness', 'gym', '运动', '健身', '体育'],
    icon: Icons.fitness_center,
  ),
  CategoryIconSpec(
    key: 'medical_services',
    label: '医疗健康',
    keywords: ['yiliao', 'medical', 'health', '医疗', '看病', '药品'],
    icon: Icons.medical_services,
  ),
  CategoryIconSpec(
    key: 'local_hospital',
    label: '医院就诊',
    keywords: ['yiyuan', 'hospital', '医院', '就诊'],
    icon: Icons.local_hospital,
  ),
  CategoryIconSpec(
    key: 'menu_book',
    label: '学习成长',
    keywords: ['xuexi', 'book', 'study', '学习', '书', '教育'],
    icon: Icons.menu_book,
  ),
  CategoryIconSpec(
    key: 'school',
    label: '学校上学',
    keywords: ['xuexiao', 'school', '学校', '上学', '学费'],
    icon: Icons.school,
  ),
  CategoryIconSpec(
    key: 'payments',
    label: '工资薪酬',
    keywords: ['gongzi', 'payments', 'salary', '工资', '薪酬', '奖金'],
    icon: Icons.payments,
  ),
  CategoryIconSpec(
    key: 'card_giftcard',
    label: '礼物红包',
    keywords: ['liwu', 'gift', 'giftcard', '礼物', '红包'],
    icon: Icons.card_giftcard,
  ),
  CategoryIconSpec(
    key: 'local_florist',
    label: '鲜花绿植',
    keywords: ['xianhua', 'florist', 'flower', '鲜花', '绿植'],
    icon: Icons.local_florist,
  ),
  CategoryIconSpec(
    key: 'savings',
    label: '储蓄存款',
    keywords: ['zhuxu', 'savings', '储蓄', '存款', '理财'],
    icon: Icons.savings,
  ),
  CategoryIconSpec(
    key: 'account_balance_wallet',
    label: '钱包账户',
    keywords: ['qianbao', 'wallet', '钱包', '账户'],
    icon: Icons.account_balance_wallet,
  ),
  CategoryIconSpec(
    key: 'more_horiz',
    label: '更多其他',
    keywords: ['gengduo', 'more', 'other', '更多', '其他'],
    icon: Icons.more_horiz,
  ),
];

/// 新增分类的默认图标键（目录内通用图标）。
const String kDefaultCategoryIconKey = 'category';

/// 历史别名键 → 规范键：旧数据与同步回填可能仍携带别名，必须继续可解析。
const Map<String, String> kCategoryIconAliases = {
  'food': 'restaurant',
  'wallet': 'account_balance_wallet',
};

/// 预设色板条目。
class CategoryPaletteColor {
  const CategoryPaletteColor(this.hex, this.label);

  /// '#RRGGBB'（大写），与 `categories.colorHex` 的存储格式一致。
  final String hex;

  final String label;
}

/// 预设色板：与种子分类、图标回退色共用的糖果色系（首版不扩色板）。
const List<CategoryPaletteColor> kCategoryPaletteColors = [
  CategoryPaletteColor('#FFC233', '琥珀橙'),
  CategoryPaletteColor('#FFF8C8', '奶油黄'),
  CategoryPaletteColor('#FFF4BD', '柠檬黄'),
  CategoryPaletteColor('#A3E496', '抹茶绿'),
  CategoryPaletteColor('#248EA6', '湖水蓝'),
  CategoryPaletteColor('#A799F5', '薰衣草紫'),
  CategoryPaletteColor('#F4978E', '珊瑚粉'),
];

/// 按稳定键（含别名）查图标目录条目；未知键返回 null。
CategoryIconSpec? categoryIconSpecOf(String iconKey) {
  final canonical = kCategoryIconAliases[iconKey] ?? iconKey;
  for (final spec in kCategoryIconCatalog) {
    if (spec.key == canonical) return spec;
  }
  return null;
}

/// 图标键 → Flutter 图标（集中解析入口之一）。未知键回退通用图标。
IconData categoryIconData(String iconKey) =>
    categoryIconSpecOf(iconKey)?.icon ?? Icons.category;

/// 图标键 → 中文名（无目录条目时回退键名本身）。
String categoryIconLabel(String iconKey) =>
    categoryIconSpecOf(iconKey)?.label ?? iconKey;

/// 把用户输入的自定义颜色规范化为 '#RRGGBB'（大写）；非法返回 null。
String? normalizeCategoryColorHex(String? raw) {
  if (raw == null) return null;
  var value = raw.trim();
  if (value.isEmpty) return null;
  if (value.startsWith('#')) value = value.substring(1);
  if (value.length != 6) return null;
  if (int.tryParse(value, radix: 16) == null) return null;
  return '#${value.toUpperCase()}';
}

/// Color → '#RRGGBB'（去除不透明 alpha 通道）。
String categoryColorHexOf(Color color) {
  final rgb = color.toARGB32() & 0xFFFFFF;
  return '#${rgb.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

/// 根据分类 hex 或图标键返回糖果色背景（集中解析入口之二），
/// 确保圆形徽章有统一手账风格；hex 非法或缺失时按图标键回退。
Color categoryCandyColor(String? colorHex, [String? iconKey]) {
  final normalized = normalizeCategoryColorHex(colorHex);
  if (normalized != null) {
    final parsed = int.tryParse(normalized.substring(1), radix: 16);
    if (parsed != null) return Color(0xFF000000 | parsed);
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
    case 'directions_bus':
    case 'train':
    case 'flight':
    case 'directions_car':
      return const Color(0xFF248EA6);
    case 'shopping_bag':
    case 'checkroom':
    case 'sports_esports':
    case 'icecream':
    case 'pets':
    case 'fitness_center':
    case 'local_florist':
      return const Color(0xFFF4978E);
    case 'home':
    case 'devices':
    case 'movie':
    case 'school':
      return const Color(0xFFA799F5);
    case 'payments':
    case 'card_giftcard':
    case 'medical_services':
    case 'local_grocery_store':
    case 'local_hospital':
      return const Color(0xFFA3E496);
    default:
      return const Color(0xFFFFF4BD);
  }
}
