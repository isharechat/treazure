/// 13 二级分类管理页（对齐正式原型 390×869）：
/// 顶栏返回方钮 + 新增分类绿胶囊 + 支出/收入薄荷绿分段切换 + 分类搜索框 +
/// 一级分类硬描边白卡（拖拽手柄/糖果色图标/编辑与快捷+子分类方钮/子分类药丸）+
/// 底部操作提示条。
///
/// 硬规则：
/// - 严格按角色控制：仅所有者且非只读副本可增删改与拖拽排序；
/// - 可编辑成员与只读副本保留浏览能力，写操作入口置灰并显示原因说明。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/category_appearance.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
import '../widgets/category_appearance_picker.dart';
import '../widgets/luo_xiaohei_assets.dart';
import '../widgets/tactile_components.dart';
import '../widgets/treazure_plugins.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  int _txType = CategoryTxType.expense;
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _collapsedParentIds = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _openEditor({Category? existing, String? defaultParentId}) async {
    final c = widget.controller;
    if (!c.isOwner || c.isReadOnlyBook) return;

    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    var parentId = existing?.parentId ?? defaultParentId;

    // 外观初值：编辑时用分类自身值；新增二级时预填父级图标/颜色作初值。
    // SHARE-32 拍板：两级外观完全独立，预填只是初值，之后各自独立编辑。
    final prefillParent =
        existing == null ? c.categoryById(defaultParentId) : null;
    var iconKey =
        existing?.icon ?? prefillParent?.icon ?? kDefaultCategoryIconKey;
    var colorInput =
        normalizeCategoryColorHex(existing?.colorHex) ??
        normalizeCategoryColorHex(prefillParent?.colorHex) ??
        categoryColorHexOf(categoryCandyColor(null, iconKey));
    var appearanceTouched = false;
    String? error;

    // 共用一二级选择器：候选上级恒为同类型的一级分类（层级上限 2，DAO 兜底）。
    final parents = c
        .topCategoriesForTxType(_txType)
        .where((cat) => cat.id != existing?.id)
        .toList();
    // 已有子分类的一级分类不能降为二级，否则形成三级。
    final canReparent =
        existing == null || c.subCategoriesOf(existing.id).isEmpty;

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setState) {
          final t = TreazureTheme.of(sheetCtx);
          final mq = MediaQuery.of(sheetCtx);
          final availableHeight =
              mq.size.height - mq.viewInsets.bottom - mq.padding.vertical - 32;
          final maxCardHeight = availableHeight.clamp(220.0, mq.size.height * 0.86);

          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: mq.viewInsets.bottom + mq.padding.bottom + 16,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: maxCardHeight),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      existing == null ? '新增分类' : '编辑分类',
                      style: t.headlineMd,
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              key: const Key('category_name_field'),
                              controller: nameCtrl,
                              decoration: const InputDecoration(
                                labelText: '分类名称',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TreazureDropdownField<String?>(
                              label: '上级分类（可选，最多两级）',
                              sheetTitle: '选择上级分类',
                              value: parentId,
                              options: [
                                const TreazureDropdownOption<String?>(
                                  value: null,
                                  label: '作为一级分类',
                                ),
                                if (canReparent)
                                  for (final p in parents)
                                    TreazureDropdownOption<String?>(
                                      value: p.id,
                                      label: '归入「${p.name}」下',
                                    ),
                              ],
                              onChanged: (v) {
                                setState(() {
                                  parentId = v;
                                  // 未手动调整过外观时跟随上级重填初值。
                                  if (!appearanceTouched) {
                                    final parent = c.categoryById(v);
                                    iconKey =
                                        parent?.icon ??
                                        kDefaultCategoryIconKey;
                                    colorInput =
                                        normalizeCategoryColorHex(
                                          parent?.colorHex,
                                        ) ??
                                        categoryColorHexOf(
                                          categoryCandyColor(null, iconKey),
                                        );
                                  }
                                });
                              },
                            ),
                            const SizedBox(height: 10),
                            CategoryAppearancePicker(
                              iconKey: iconKey,
                              colorInput: colorInput,
                              onIconSelected: (key) {
                                appearanceTouched = true;
                                setState(() => iconKey = key);
                              },
                              onColorInputChanged: (raw) {
                                appearanceTouched = true;
                                setState(() {
                                  colorInput = raw;
                                  // 重新输入为合法颜色时清掉保存拦截提示。
                                  if (error != null &&
                                      normalizeCategoryColorHex(raw) != null) {
                                    error = null;
                                  }
                                });
                              },
                            ),
                            if (error != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                error!,
                                style: t.bodySm.copyWith(color: t.coralInk),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TactileButton(
                      key: const Key('category_save_button'),
                      label: existing == null ? '创建分类' : '保存分类',
                      expanded: true,
                      onPressed: () async {
                        final name = nameCtrl.text.trim();
                        if (name.isEmpty) {
                          setState(() => error = '请输入分类名称');
                          return;
                        }
                        final colorHex = normalizeCategoryColorHex(colorInput);
                        if (colorHex == null) {
                          setState(
                            () => error = '颜色格式需为 #RRGGBB，如 #FFC233',
                          );
                          return;
                        }
                        try {
                          if (existing == null) {
                            await c.createCategory(
                              name: name,
                              txType: _txType,
                              icon: iconKey,
                              colorHex: colorHex,
                              parentId: parentId,
                            );
                          } else {
                            await c.updateCategory(
                              existing.id,
                              name: name,
                              icon: iconKey,
                              colorHex: colorHex,
                              parentId: parentId,
                              clearParent: parentId == null,
                            );
                          }
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        } on LedgerValidationException catch (e) {
                          if (sheetCtx.mounted) {
                            setState(() => error = e.message);
                          }
                        } on InsufficientRoleException {
                          if (sheetCtx.mounted) {
                            setState(() => error = kOwnerOnlyReasonText);
                          }
                        }
                      },
                    ),
                    if (existing != null) ...[
                      const SizedBox(height: 8),
                      TactileButton(
                        label: '删除该分类',
                        variant: TactileButtonVariant.danger,
                        expanded: true,
                        onPressed: () async {
                          await c.softDeleteCategory(existing.id);
                          if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _onReorderParents(
    List<Category> topLevel,
    int oldIndex,
    int newIndex,
  ) async {
    final mutable = List<Category>.from(topLevel);
    final moved = mutable.removeAt(oldIndex);
    mutable.insert(newIndex, moved);
    await widget.controller.reorderCategories(
      mutable.map((e) => e.id).toList(growable: false),
    );
    if (mounted) showTreazureToast(context, '已保存分类排序');
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    final c = widget.controller;

    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final hasRole =
            (c.currentSyncState?.role ?? c.activeBookEntry?.role) != null;
        final isOwner = c.isGuest || (hasRole && c.isOwner);
        final readOnly = c.isReadOnlyBook;
        final canManage = isOwner && !readOnly;

        final allActive = c.activeCategories;
        final expenseCount = allActive
            .where((cat) => cat.txType == CategoryTxType.expense)
            .length;
        final incomeCount = allActive
            .where((cat) => cat.txType == CategoryTxType.income)
            .length;

        final allOfType = allActive
            .where((cat) => cat.txType == _txType)
            .toList()
          ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

        final topLevelAll = allOfType
            .where((cat) => cat.parentId == null)
            .toList();
        final childrenMap = <String, List<Category>>{};
        for (final cat in allOfType) {
          if (cat.parentId != null) {
            childrenMap.putIfAbsent(cat.parentId!, () => []).add(cat);
          }
        }
        for (final list in childrenMap.values) {
          list.sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
        }

        final q = _searchQuery.trim().toLowerCase();
        final filteredParents = q.isEmpty
            ? topLevelAll
            : topLevelAll.where((parent) {
                if (parent.name.toLowerCase().contains(q)) return true;
                final kids = childrenMap[parent.id] ?? const [];
                return kids.any((k) => k.name.toLowerCase().contains(q));
              }).toList();

        return Scaffold(
          backgroundColor: t.canvas,
          body: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              children: [
                // 顶栏：返回方钮 + 二级分类管理 + 新增分类绿胶囊
                Row(
                  children: [
                    Tooltip(
                      message: 'Back',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).maybePop(),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: t.surface,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: t.ink,
                              width: TreazureTheme.strokeRegular,
                            ),
                            boxShadow: t.hardSm,
                          ),
                          child: Icon(
                            Icons.arrow_back_rounded,
                            size: 20,
                            color: t.ink,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text('二级分类管理', style: t.headlineMd)),
                    TactileButton(
                      key: const Key('categories_add_button'),
                      label: '新增分类',
                      compact: true,
                      onPressed: canManage ? () => _openEditor() : null,
                    ),
                  ],
                ),
                if (!canManage) ...[
                  const SizedBox(height: 8),
                  Text(
                    readOnly ? '只读副本不能修改分类' : kOwnerOnlyReasonText,
                    style: t.bodySm.copyWith(color: t.readOnlyInk),
                  ),
                ],
                const SizedBox(height: 14),

                // 1. 支出分类(N) / 收入分类(N) 薄荷绿滑动分段
                TreazureSlidingSegment<int>(
                  value: _txType,
                  onChanged: (next) => setState(() => _txType = next),
                  backgroundColor: t.surfaceSunken,
                  borderColor: t.ink,
                  itemPadding: const EdgeInsets.symmetric(vertical: 9),
                  textStyle: t.labelMd,
                  options: [
                    TreazureSlidingSegmentOption<int>(
                      value: CategoryTxType.expense,
                      label: '支出分类 ($expenseCount)',
                      activeColor: t.mint,
                      activeTextColor: t.onAccentInk,
                      inactiveTextColor: t.inkSoft,
                    ),
                    TreazureSlidingSegmentOption<int>(
                      value: CategoryTxType.income,
                      label: '收入分类 ($incomeCount)',
                      activeColor: t.mint,
                      activeTextColor: t.onAccentInk,
                      inactiveTextColor: t.inkSoft,
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 2. 分类搜索框
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: '搜索一级或二级分类',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.close_rounded),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 14),

                // 3. 分类卡片树
                TreazureDirectionalSwitcher(
                  direction: _txType == CategoryTxType.income ? 1 : -1,
                  duration: const Duration(milliseconds: 170),
                  alignment: Alignment.topCenter,
                  child: filteredParents.isEmpty
                      ? TactileCard(
                          key: ValueKey('cat_empty_$_txType'),
                          radius: TreazureTheme.radiusXl,
                          child: Row(
                            children: [
                              const LuoIllustration(
                                asset: LuoAsset.categoryCubesTrio,
                                width: 52,
                                height: 42,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  q.isEmpty
                                      ? '当前类型下暂无分类'
                                      : '没有找到匹配「$_searchQuery」的分类',
                                  style: t.bodyMd,
                                ),
                              ),
                            ],
                          ),
                        )
                      : (canManage && q.isEmpty
                            ? ReorderableListView.builder(
                                key: ValueKey('cat_reorder_$_txType'),
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                buildDefaultDragHandles: false,
                                itemCount: filteredParents.length,
                                onReorderItem: (oldIdx, newIdx) =>
                                    _onReorderParents(
                                      filteredParents,
                                      oldIdx,
                                      newIdx,
                                    ),
                                itemBuilder: (ctx, index) {
                                  final parent = filteredParents[index];
                                  return _buildParentCard(
                                    t,
                                    parent,
                                    childrenMap[parent.id] ?? const [],
                                    canManage: canManage,
                                    readOnly: readOnly,
                                    reorderIndex: index,
                                  );
                                },
                              )
                            : Column(
                                key: ValueKey('cat_static_$_txType'),
                                children: [
                                  for (final parent in filteredParents)
                                    _buildParentCard(
                                      t,
                                      parent,
                                      childrenMap[parent.id] ?? const [],
                                      canManage: canManage,
                                      readOnly: readOnly,
                                      reorderIndex: null,
                                    ),
                                ],
                              )),
                ),

                // 4. 底部操作提示条
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: t.surfaceSunken,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: t.divider),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.drag_indicator_rounded,
                        size: 17,
                        color: t.inkSoft,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          canManage
                              ? '长按左侧手柄调整顺序，点按子分类可编辑或删除。'
                              : '可编辑成员仅可浏览分类列表；如需新增或调整分类请联系账本所有者。',
                          style: t.labelSm.copyWith(color: t.inkSoft),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildParentCard(
    TreazureTheme t,
    Category parent,
    List<Category> children, {
    required bool canManage,
    required bool readOnly,
    required int? reorderIndex,
  }) {
    final collapsed =
        _searchQuery.trim().isEmpty &&
        _collapsedParentIds.contains(parent.id);
    final candyBg = categoryCandyColor(parent.colorHex, parent.icon);

    return Padding(
      key: ValueKey('cat_parent_${parent.id}'),
      padding: const EdgeInsets.only(bottom: 12),
      child: RepaintBoundary(
        child: TactileCard(
          radius: TreazureTheme.radiusXl,
          readOnly: readOnly,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                borderRadius: collapsed
                    ? BorderRadius.circular(TreazureTheme.radiusXl)
                    : const BorderRadius.vertical(
                        top: Radius.circular(TreazureTheme.radiusXl),
                      ),
                onTap: () => setState(() {
                  if (_collapsedParentIds.contains(parent.id)) {
                    _collapsedParentIds.remove(parent.id);
                  } else {
                    _collapsedParentIds.add(parent.id);
                  }
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      if (reorderIndex != null)
                        ReorderableDragStartListener(
                          index: reorderIndex,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: Icon(
                              Icons.drag_indicator_rounded,
                              size: 18,
                              color: t.inkSoft,
                            ),
                          ),
                        ),
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: readOnly ? t.readOnlySurface : candyBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: readOnly ? t.readOnlyInk : t.ink,
                            width: 1.8,
                          ),
                        ),
                        child: Icon(
                          categoryIconData(parent.icon),
                          size: 20,
                          color: t.onAccentInk,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(parent.name, style: t.labelLg),
                            const SizedBox(height: 2),
                            Text('${children.length} 个子分类', style: t.bodySm),
                          ],
                        ),
                      ),
                      if (!collapsed && canManage) ...[
                        IconButton(
                          tooltip: '编辑一级分类',
                          onPressed: () => _openEditor(existing: parent),
                          icon: Icon(
                            Icons.edit_outlined,
                            size: 19,
                            color: t.inkSoft,
                          ),
                        ),
                        Tooltip(
                          message: '添加子分类',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () =>
                                _openEditor(defaultParentId: parent.id),
                            child: Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                color: t.mint,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: t.ink,
                                  width: TreazureTheme.strokeRegular,
                                ),
                              ),
                              child: Icon(
                                Icons.add_rounded,
                                size: 20,
                                color: t.onAccentInk,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ] else if (!canManage)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Icon(
                            Icons.lock_outline,
                            size: 16,
                            color: t.readOnlyInk,
                          ),
                        ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => setState(() {
                          if (_collapsedParentIds.contains(parent.id)) {
                            _collapsedParentIds.remove(parent.id);
                          } else {
                            _collapsedParentIds.add(parent.id);
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: AnimatedRotation(
                            turns: collapsed ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOutCubic,
                            child: Icon(
                              Icons.expand_less_rounded,
                              size: 20,
                              color: t.inkSoft,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              TreazureAnimatedCollapse(
                expanded: !collapsed,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Divider(height: 1, thickness: 1.2, color: t.divider),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                      child: children.isEmpty
                          ? Text(
                              canManage ? '暂无子分类，点右上角 + 可快速新增' : '暂无子分类',
                              style: t.bodySm,
                            )
                          : Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final child in children)
                                  InkWell(
                                    onTap: canManage
                                        ? () => _openEditor(existing: child)
                                        : null,
                                    borderRadius: BorderRadius.circular(999),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: t.surface,
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                        border: Border.all(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : t.ink,
                                          width: TreazureTheme.strokeHairline,
                                        ),
                                      ),
                                      child: Text(
                                        child.name,
                                        style: t.labelMd.copyWith(
                                          color: readOnly
                                              ? t.readOnlyInk
                                              : t.ink,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
