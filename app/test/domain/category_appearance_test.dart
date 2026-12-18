import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Icons;
import 'package:treazure/domain/ledger/category_appearance.dart';
import 'package:treazure/domain/ledger/ledger_rules.dart';
import 'package:treazure/domain/ledger/money.dart';

/// SHARE-32 分类外观：共用图标/色板目录与集中外观解析的契约测试。
void main() {
  group('图标目录', () {
    test('键唯一、标签非空、搜索词小写', () {
      final keys = <String>{};
      for (final spec in kCategoryIconCatalog) {
        expect(keys.add(spec.key), isTrue, reason: '图标键重复：${spec.key}');
        expect(spec.key.length, lessThanOrEqualTo(FieldLength.icon));
        expect(spec.label, isNotEmpty);
        for (final keyword in spec.keywords) {
          expect(
            keyword,
            keyword.toLowerCase(),
            reason: '搜索词应小写：${spec.key}/$keyword',
          );
        }
      }
    });

    test('既有键与别名全部可解析，未知键回退通用图标', () {
      // 历史内联 14 键 + 种子分类用到的全部键，一个都不能丢。
      const legacyKeys = [
        'restaurant',
        'lunch_dining',
        'local_cafe',
        'local_grocery_store',
        'home',
        'shopping_bag',
        'directions_subway',
        'local_taxi',
        'bolt',
        'sports_esports',
        'movie',
        'payments',
        'card_giftcard',
        'savings',
        'icecream',
        'checkroom',
        'devices',
        'train',
        'medical_services',
        'menu_book',
        'account_balance_wallet',
        'more_horiz',
      ];
      for (final key in legacyKeys) {
        expect(categoryIconSpecOf(key), isNotNull, reason: '既有图标键缺失：$key');
      }
      expect(
        categoryIconData('food'),
        Icons.restaurant,
        reason: '别名 food 必须继续解析为餐饮图标',
      );
      expect(
        categoryIconData('wallet'),
        Icons.account_balance_wallet,
        reason: '别名 wallet 必须继续解析为钱包图标',
      );
      expect(categoryIconData('不存在的键'), Icons.category);
      expect(categoryIconLabel('不存在的键'), '不存在的键');
    });

    test('种子分类的图标键与颜色 hex 全部符合目录契约', () {
      for (final spec in kDefaultBookSeedCategories) {
        expect(
          categoryIconSpecOf(spec.icon),
          isNotNull,
          reason: '种子分类 ${spec.seedKey} 的图标键不在目录：${spec.icon}',
        );
        expect(
          normalizeCategoryColorHex(spec.colorHex),
          isNotNull,
          reason: '种子分类 ${spec.seedKey} 的颜色非法：${spec.colorHex}',
        );
        expect(
          normalizeCategoryColorHex(spec.colorHex),
          spec.colorHex,
          reason: '种子分类 ${spec.seedKey} 的颜色应为大写 #RRGGBB 规范形',
        );
      }
    });
  });

  group('颜色规范化与解析', () {
    test('normalizeCategoryColorHex 接受常见输入、拒绝非法输入', () {
      expect(normalizeCategoryColorHex('#FFC233'), '#FFC233');
      expect(normalizeCategoryColorHex('ffc233'), '#FFC233');
      expect(normalizeCategoryColorHex(' FFC233 '), '#FFC233');
      expect(normalizeCategoryColorHex('#12abef'), '#12ABEF');
      expect(normalizeCategoryColorHex('#12345'), isNull);
      expect(normalizeCategoryColorHex('#1234567'), isNull);
      expect(normalizeCategoryColorHex('#GGHHII'), isNull);
      expect(normalizeCategoryColorHex(''), isNull);
      expect(normalizeCategoryColorHex('   '), isNull);
      expect(normalizeCategoryColorHex(null), isNull);
    });

    test('categoryColorHexOf 输出大写 #RRGGBB', () {
      expect(categoryColorHexOf(const Color(0xFFFFC233)), '#FFC233');
      expect(categoryColorHexOf(const Color(0xFF0A1B2C)), '#0A1B2C');
    });

    test('categoryCandyColor：显式 hex 优先，非法回退图标，未知回退默认', () {
      expect(
        categoryCandyColor('#123456', 'restaurant'),
        const Color(0xFF123456),
      );
      expect(
        categoryCandyColor('非法', 'restaurant'),
        const Color(0xFFFFC233),
        reason: '非法 hex 必须回退到图标对应糖果色',
      );
      expect(categoryCandyColor(null, 'local_cafe'), const Color(0xFFFFF8C8));
      expect(categoryCandyColor(null, 'flight'), const Color(0xFF248EA6));
      expect(categoryCandyColor(null, 'unknown_icon'), const Color(0xFFFFF4BD));
      expect(categoryCandyColor(null, null), const Color(0xFFFFF4BD));
    });

    test('预设色板全部可被集中解析原样还原', () {
      for (final preset in kCategoryPaletteColors) {
        expect(
          categoryColorHexOf(categoryCandyColor(preset.hex)),
          preset.hex,
          reason: '色板 ${preset.hex} 解析回写不一致',
        );
        expect(preset.hex, matches(r'^#[0-9A-F]{6}$'));
      }
    });

    test('图标回退色与色板一致：目录图标的默认色都在色板或默认色内', () {
      const allowed = {
        '#FFC233',
        '#FFF8C8',
        '#FFF4BD',
        '#A3E496',
        '#248EA6',
        '#A799F5',
        '#F4978E',
      };
      for (final spec in kCategoryIconCatalog) {
        final hex = categoryColorHexOf(categoryCandyColor(null, spec.key));
        expect(
          allowed.contains(hex),
          isTrue,
          reason: '图标 ${spec.key} 的回退色 $hex 不在糖果色系内',
        );
      }
    });
  });
}
