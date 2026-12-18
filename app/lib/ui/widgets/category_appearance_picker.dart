/// 共用分类外观选择器：可搜索图标目录 + 预设色板 + 自定义颜色。
///
/// 供分类编辑器等需要「名称、图标和颜色（预设和自定义）」编辑的界面复用；
/// 图标与色板的唯一来源是 [kCategoryIconCatalog] / [kCategoryPaletteColors]，
/// 外观解析统一走 [categoryCandyColor]，此处不再内联任何图标键或码点。
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/ledger/category_appearance.dart';
import '../theme/treazure_theme.dart';

/// 分类外观选择器。
///
/// 值由调用方持有（[iconKey] / [colorInput]），本组件只上报用户选择：
/// - [onIconSelected]：点选目录图标；
/// - [onColorInputChanged]：点选预设色板或输入自定义 hex（原始文本）。
/// 自定义文本是否合法由调用方在保存时用 [normalizeCategoryColorHex] 判定，
/// 本组件仅做输入时的即时提示。
class CategoryAppearancePicker extends StatefulWidget {
  const CategoryAppearancePicker({
    super.key,
    required this.iconKey,
    required this.colorInput,
    required this.onIconSelected,
    required this.onColorInputChanged,
  });

  /// 当前选中的图标键（须为目录键或已知别名）。
  final String iconKey;

  /// 当前颜色输入原文：预设 hex 或用户自定义文本。
  final String colorInput;

  final ValueChanged<String> onIconSelected;
  final ValueChanged<String> onColorInputChanged;

  @override
  State<CategoryAppearancePicker> createState() =>
      _CategoryAppearancePickerState();
}

class _CategoryAppearancePickerState extends State<CategoryAppearancePicker> {
  String _query = '';
  late final TextEditingController _customColorCtrl = TextEditingController(
    text: widget.colorInput,
  );

  @override
  void didUpdateWidget(covariant CategoryAppearancePicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 外部预填/重填（如切换上级分类）时同步自定义色输入框；
    // 用户正在输入的文本不回写（onChanged 只由用户输入触发，不会成环）。
    if (widget.colorInput != oldWidget.colorInput &&
        _customColorCtrl.text != widget.colorInput) {
      _customColorCtrl.text = widget.colorInput;
      _customColorCtrl.selection = TextSelection.collapsed(
        offset: _customColorCtrl.text.length,
      );
    }
  }

  @override
  void dispose() {
    _customColorCtrl.dispose();
    super.dispose();
  }

  List<CategoryIconSpec> get _filteredIcons {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return kCategoryIconCatalog;
    return kCategoryIconCatalog.where((spec) {
      if (spec.label.toLowerCase().contains(q)) return true;
      if (spec.key.toLowerCase().contains(q)) return true;
      return spec.keywords.any((k) => k.toLowerCase().contains(q));
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final icons = _filteredIcons;
    final selectedSpec = categoryIconSpecOf(widget.iconKey);
    final normalized = normalizeCategoryColorHex(widget.colorInput);
    final customInvalid =
        widget.colorInput.trim().isNotEmpty && normalized == null;

    return Column(
      key: const Key('category_appearance_picker'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 预览：糖果色徽章 + 图标名，所见即所得。
        Row(
          children: [
            Container(
              key: const Key('category_appearance_preview'),
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: categoryCandyColor(normalized, widget.iconKey),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.ink, width: 1.8),
              ),
              child: Icon(
                selectedSpec?.icon ?? Icons.category,
                size: 20,
                color: t.onAccentInk,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                '预览 · ${selectedSpec?.label ?? widget.iconKey}'
                '${normalized == null ? '' : ' · $normalized'}',
                style: t.bodySm,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),

        // 图标搜索。
        TextField(
          key: const Key('category_icon_search_field'),
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: '搜索图标，如「咖啡」「地铁」',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _query = '';
                      setState(() {});
                    },
                    icon: const Icon(Icons.close_rounded),
                  )
                : null,
            isDense: true,
          ),
        ),
        const SizedBox(height: 8),

        // 可搜索图标目录。
        SizedBox(
          height: 118,
          child: icons.isEmpty
              ? Center(
                  child: Text(
                    '没有找到匹配「${_query.trim()}」的图标',
                    style: t.bodySm.copyWith(color: t.inkSoft),
                  ),
                )
              : SingleChildScrollView(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final spec in icons)
                        _IconChip(
                          key: Key('category_icon_chip_${spec.key}'),
                          spec: spec,
                          selected: selectedSpec?.key == spec.key,
                          onTap: () => widget.onIconSelected(spec.key),
                        ),
                    ],
                  ),
                ),
        ),
        const SizedBox(height: 10),

        // 预设色板。
        Text('颜色', style: t.labelMd),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in kCategoryPaletteColors)
              Tooltip(
                message: preset.label,
                child: InkWell(
                  key: Key('category_palette_swatch_${preset.hex}'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => widget.onColorInputChanged(preset.hex),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: Color(
                        0xFF000000 |
                            int.parse(preset.hex.substring(1), radix: 16),
                      ),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: t.ink,
                        width: normalized == preset.hex
                            ? TreazureTheme.strokeBold
                            : TreazureTheme.strokeHairline,
                      ),
                    ),
                    child: normalized == preset.hex
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: _isLightColor(preset.hex)
                                ? t.ink
                                : Colors.white,
                          )
                        : null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),

        // 自定义颜色。
        TextField(
          key: const Key('category_custom_color_field'),
          controller: _customColorCtrl,
          onChanged: widget.onColorInputChanged,
          decoration: InputDecoration(
            labelText: '自定义颜色（#RRGGBB）',
            isDense: true,
            prefixIcon: Padding(
              padding: const EdgeInsets.all(12),
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: normalized == null
                      ? t.surfaceSunken
                      : Color(
                          0xFF000000 |
                              int.parse(normalized.substring(1), radix: 16),
                        ),
                  shape: BoxShape.circle,
                  border: Border.all(color: t.ink, width: 1.2),
                ),
              ),
            ),
            errorText: customInvalid ? '颜色格式需为 #RRGGBB，如 #FFC233' : null,
          ),
        ),
      ],
    );
  }
}

class _IconChip extends StatelessWidget {
  const _IconChip({
    super.key,
    required this.spec,
    required this.selected,
    required this.onTap,
  });

  final CategoryIconSpec spec;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return Tooltip(
      message: '${spec.label}（${spec.key}）',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          width: 58,
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: selected ? t.mint : t.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: t.ink,
              width: selected
                  ? TreazureTheme.strokeRegular
                  : TreazureTheme.strokeHairline,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(spec.icon, size: 20, color: t.ink),
              const SizedBox(height: 2),
              Text(
                spec.label,
                style: t.labelSm.copyWith(
                  color: selected ? t.onAccentInk : t.ink,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 判断糖果色是否为浅色（决定选中对勾用深色还是白色）。
bool _isLightColor(String hex) {
  final rgb = int.parse(hex.substring(1), radix: 16);
  final r = (rgb >> 16) & 0xFF;
  final g = (rgb >> 8) & 0xFF;
  final b = rgb & 0xFF;
  return (r * 299 + g * 587 + b * 114) / 1000 > 150;
}
