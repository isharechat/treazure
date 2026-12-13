/// 一级 / 二级分类管理页（v1-04）。
///
/// 严格按角色控制：所有者可增删改，可编辑成员入口置灰并展示原因说明。
library;

import 'package:material_ui/material_ui.dart';

import '../../app/treazure_controller.dart';
import '../../data/local/app_database.dart';
import '../../domain/ledger/ledger_exceptions.dart';
import '../../domain/ledger/ledger_rules.dart';
import '../../domain/ledger/money.dart';
import '../../domain/sync/app_terminology.dart';
import '../theme/treazure_theme.dart';
import '../widgets/tactile_components.dart';

class CategoriesPage extends StatefulWidget {
  const CategoriesPage({super.key, required this.controller});

  final TreazureController controller;

  @override
  State<CategoriesPage> createState() => _CategoriesPageState();
}

class _CategoriesPageState extends State<CategoriesPage> {
  int _txType = CategoryTxType.expense;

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

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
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
                    DropdownButtonFormField<String?>(
                      initialValue: parentId,
                      decoration: const InputDecoration(labelText: '上级分类（可选，最多两级）'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('作为一级分类'),
                        ),
                        for (final p in parents)
                          DropdownMenuItem<String?>(
                            value: p.id,
                            child: Text('归入「${p.name}」下'),
                          ),
                      ],
                      onChanged: (v) => setState(() => parentId = v),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      children: [
                        for (final key in const [
                          'restaurant',
                          'lunch_dining',
                          'local_cafe',
                          'home',
                          'shopping_bag',
                          'directions_subway',
                          'movie',
                          'payments',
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
          );
        },
      ),
    );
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

        final all = c.activeCategories
            .where((cat) => cat.txType == _txType)
            .toList();
        final topLevel = all.where((cat) => cat.parentId == null).toList();
        final childrenMap = <String, List<Category>>{};
        for (final cat in all) {
          if (cat.parentId != null) {
            childrenMap.putIfAbsent(cat.parentId!, () => []).add(cat);
          }
        }

        return Scaffold(
          appBar: AppBar(title: const Text('分类管理')),
          body: ListView(
            padding: const EdgeInsets.all(TreazureTheme.spaceMd),
            children: [
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: CategoryTxType.expense, label: Text('支出分类')),
                  ButtonSegment(value: CategoryTxType.income, label: Text('收入分类')),
                ],
                selected: {_txType},
                onSelectionChanged: (s) => setState(() => _txType = s.first),
              ),
              const SizedBox(height: TreazureTheme.spaceSm),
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
              for (final parent in topLevel) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TactileCard(
                    readOnly: readOnly,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(categoryIconData(parent.icon), color: t.ink),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(parent.name, style: t.headlineSm),
                            ),
                            if (canManage) ...[
                              IconButton(
                                tooltip: '加子分类',
                                onPressed: () =>
                                    _openEditor(defaultParentId: parent.id),
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                              IconButton(
                                tooltip: '编辑分类',
                                onPressed: () => _openEditor(existing: parent),
                                icon: const Icon(Icons.edit_outlined),
                              ),
                            ] else
                              Icon(
                                Icons.lock_outline,
                                size: 16,
                                color: t.readOnlyInk,
                              ),
                          ],
                        ),
                        finalChildrenWidget(
                          t,
                          childrenMap[parent.id] ?? const [],
                          canManage,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget finalChildrenWidget(
    TreazureTheme t,
    List<Category> children,
    bool canManage,
  ) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final child in children)
            InkWell(
              onTap: canManage ? () => _openEditor(existing: child) : null,
              borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: t.surfaceSunken,
                  borderRadius: BorderRadius.circular(TreazureTheme.radiusPill),
                  border: Border.all(
                    color: t.divider,
                    width: TreazureTheme.strokeHairline,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      categoryIconData(child.icon),
                      size: 14,
                      color: t.inkSoft,
                    ),
                    const SizedBox(width: 4),
                    Text(child.name, style: t.labelMd),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
