/// P1-3 二级分类管理页（v1-04）：搜索过滤 + 支出/收入切换 + 折叠树状卡片 + 拖拽排序 + 角色权限控制。
///
/// 严格按角色控制：所有者可增删改与拖拽排序；可编辑成员与只读副本入口置灰并展示原因说明。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../theme/treazure_transitions.dart';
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
    var iconKey = existing?.icon ?? 'restaurant';
    String? error;

    final parents = c.activeCategories
        .where(
          (cat) =>
              cat.txType == _txType &&
              cat.parentId == null &&
              cat.id != existing?.id,
        )
        .toList();

    await showTreazureModalSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setState) {
          final t = TreazureTheme.of(sheetCtx);
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 16,
                bottom: MediaQuery.of(sheetCtx).viewInsets.bottom + 16,
              ),
              child: TactileCard(
                radius: TreazureTheme.radiusXl,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        existing == null ? '新增分类' : '编辑分类',
                        style: t.headlineMd,
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('category_name_field'),
                        controller: nameCtrl,
                        decoration: const InputDecoration(labelText: '分类名称'),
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
                          for (final p in parents)
                            TreazureDropdownOption<String?>(
                              value: p.id,
                              label: '归入「${p.name}」下',
                            ),
                        ],
                        onChanged: (v) => setState(() => parentId = v),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final key in const [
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
                          ])
                            ChoiceChip(
                              label: Icon(categoryIconData(key), size: 18),
                              selected: iconKey == key,
                              onSelected: (_) => setState(() => iconKey = key),
                            ),
                        ],
                      ),
                      if (error != null) ...[
                        const SizedBox(height: 8),
                        Text(error!, style: t.bodySm.copyWith(color: t.coralInk)),
                      ],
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
                          try {
                            if (existing == null) {
                              await c.createCategory(
                                name: name,
                                txType: _txType,
                                icon: iconKey,
                                parentId: parentId,
                              );
                            } else {
                              await c.updateCategory(
                                existing.id,
                                name: name,
                                icon: iconKey,
                                parentId: parentId,
                                clearParent: parentId == null,
                              );
                            }
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                          } on LedgerValidationException catch (e) {
                            setState(() => error = e.message);
                          } on InsufficientRoleException {
                            setState(() => error = kOwnerOnlyReasonText);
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
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        final isOwner = c.isOwner;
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
          appBar: AppBar(
            title: const Text('二级分类管理'),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: const LuoIllustration(
                  asset: LuoAsset.categoryCubesTrio,
                  width: 44,
                  height: 36,
                ),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(TreazureTheme.spaceMd),
            children: [
              // 1. 支出分类(N) / 收入分类(N) 滑动分段切换
              TreazureSlidingSegment<int>(
                value: _txType,
                onChanged: (next) => setState(() => _txType = next),
                backgroundColor: t.surface,
                borderColor: t.ink,
                shadows: t.hardSm,
                itemPadding: const EdgeInsets.symmetric(vertical: 9),
                textStyle: t.labelMd,
                options: [
                  TreazureSlidingSegmentOption<int>(
                    value: CategoryTxType.expense,
                    label: '支出分类 ($expenseCount)',
                    activeColor: t.butter,
                    activeTextColor: const Color(0xFF3A2416),
                    inactiveTextColor: t.inkSoft,
                  ),
                  TreazureSlidingSegmentOption<int>(
                    value: CategoryTxType.income,
                    label: '收入分类 ($incomeCount)',
                    activeColor: t.mint,
                    activeTextColor: const Color(0xFF3A2416),
                    inactiveTextColor: t.inkSoft,
                  ),
                ],
              ),
              const SizedBox(height: TreazureTheme.spaceSm),

              // 2. 分类搜索框
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                decoration: InputDecoration(
                  hintText: '搜索一级或二级分类…',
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
              const SizedBox(height: TreazureTheme.spaceSm),

              // 3. 新增一级分类按钮 + 权限说明
              TactileButton(
                key: const Key('categories_add_button'),
                label: '新增分类',
                icon: Icons.add_rounded,
                expanded: true,
                disabledReason: readOnly
                    ? '只读副本不能修改分类'
                    : (!isOwner ? kOwnerOnlyReasonText : null),
                onPressed: canManage ? () => _openEditor() : null,
              ),
              const SizedBox(height: TreazureTheme.spaceMd),

              // 4. 分类折叠卡片树（支持平滑切换与折叠 + 搜索为空且为所有者时支持长按拖拽排序）
              TreazureDirectionalSwitcher(
                direction: _txType == CategoryTxType.income ? 1 : -1,
                duration: const Duration(milliseconds: 170),
                alignment: Alignment.topCenter,
                child: filteredParents.isEmpty
                    ? TactileCard(
                        key: ValueKey('cat_empty_$_txType'),
                        child: Row(
                          children: [
                            const LuoIllustration(
                              asset: LuoAsset.categoryCubesTrio,
                              width: 56,
                              height: 46,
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
                                for (
                                  var i = 0;
                                  i < filteredParents.length;
                                  i++
                                )
                                  _buildParentCard(
                                    t,
                                    filteredParents[i],
                                    childrenMap[filteredParents[i].id] ??
                                        const [],
                                    canManage: canManage,
                                    readOnly: readOnly,
                                    reorderIndex: null,
                                  ),
                              ],
                            )),
              ),

              // 5. 奶油黄手账小贴士卡
              const SizedBox(height: TreazureTheme.spaceSm),
              TactileCard(
                backgroundColor: t.butter,
                showShadow: false,
                child: Row(
                  children: [
                    const LuoIllustration(
                      asset: LuoAsset.categoryCubesTrio,
                      width: 48,
                      height: 40,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        canManage
                            ? '长按左侧 ≡ 图标可自由调整分类排序喵~ 点击子分类胶囊可修改或删除'
                            : '可编辑成员仅可浏览分类列表；如需新增或调整分类请联系账本所有者',
                        style: t.bodySm.copyWith(color: const Color(0xFF3A2416)),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
          readOnly: readOnly,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: readOnly ? t.readOnlySurface : t.surface,
                  borderRadius: collapsed
                      ? BorderRadius.circular(TreazureTheme.radiusLg)
                      : const BorderRadius.vertical(
                          top: Radius.circular(TreazureTheme.radiusLg),
                        ),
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
                            color: t.inkSoft,
                          ),
                        ),
                      ),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: readOnly ? t.readOnlySurface : candyBg,
                        borderRadius: BorderRadius.circular(
                          TreazureTheme.radiusMd,
                        ),
                        border: Border.all(
                          color: readOnly ? t.readOnlyInk : t.ink,
                          width: 1.8,
                        ),
                      ),
                      child: Icon(
                        categoryIconData(parent.icon),
                        size: 20,
                        color: const Color(0xFF3A2416),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: canManage
                            ? () => _openEditor(existing: parent)
                            : null,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(parent.name, style: t.headlineSm),
                            Text('${children.length} 个子分类', style: t.bodySm),
                          ],
                        ),
                      ),
                    ),
                    if (canManage)
                      IconButton(
                        tooltip: '编辑一级分类',
                        onPressed: () => _openEditor(existing: parent),
                        icon: const Icon(Icons.edit_outlined, size: 19),
                      )
                    else
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: t.readOnlyInk,
                        ),
                      ),
                    InkWell(
                      borderRadius: BorderRadius.circular(
                        TreazureTheme.radiusSm,
                      ),
                      onTap: () => setState(() {
                        if (_collapsedParentIds.contains(parent.id)) {
                          _collapsedParentIds.remove(parent.id);
                        } else {
                          _collapsedParentIds.add(parent.id);
                        }
                      }),
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: t.surfaceSunken,
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusSm,
                          ),
                          border: Border.all(color: t.ink, width: 1.5),
                        ),
                        child: AnimatedRotation(
                          turns: collapsed ? 0.5 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          child: Icon(
                            Icons.expand_less_rounded,
                            size: 18,
                            color: t.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TreazureAnimatedCollapse(
                expanded: !collapsed,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surfaceSunken,
                    border: Border(
                      top: BorderSide(color: t.divider, width: 1.2),
                    ),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(TreazureTheme.radiusLg),
                    ),
                  ),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final child in children)
                        InkWell(
                          onTap: canManage
                              ? () => _openEditor(existing: child)
                              : null,
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusPill,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: t.surface,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusPill,
                              ),
                              border: Border.all(color: t.ink, width: 1.6),
                              boxShadow: t.hardSm,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  categoryIconData(child.icon),
                                  size: 14,
                                  color: t.inkSoft,
                                ),
                                const SizedBox(width: 5),
                                Text(child.name, style: t.labelMd),
                              ],
                            ),
                          ),
                        ),
                      if (canManage)
                        InkWell(
                          onTap: () => _openEditor(defaultParentId: parent.id),
                          borderRadius: BorderRadius.circular(
                            TreazureTheme.radiusPill,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: t.mint,
                              borderRadius: BorderRadius.circular(
                                TreazureTheme.radiusPill,
                              ),
                              border: Border.all(
                                color: const Color(0xFF3A2416),
                                width: 1.6,
                              ),
                              boxShadow: t.hardSm,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.add_rounded,
                                  size: 15,
                                  color: Color(0xFF3A2416),
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  '添加子分类',
                                  style: t.labelMd.copyWith(
                                    color: const Color(0xFF3A2416),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
