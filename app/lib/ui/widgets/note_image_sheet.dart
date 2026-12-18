import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/local_note_images.dart';
import '../theme/treazure_theme.dart';
import 'tactile_components.dart';
import '../theme/treazure_transitions.dart';

typedef NoteImageChoice = ({
  String note,
  List<File> files,
  List<File> pickedCopies,
});

class NoteImageSheet extends StatefulWidget {
  const NoteImageSheet({
    super.key,
    required this.initialNote,
    required this.initialImages,
    this.picker,
  });
  final String initialNote;
  final List<File> initialImages;
  final ImagePicker? picker;
  @override
  State<NoteImageSheet> createState() => _NoteImageSheetState();
}

class _NotePanel extends StatelessWidget {
  const _NotePanel({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: TreazureTheme.of(context).canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    clipBehavior: Clip.antiAlias,
    child: child,
  );
}

class _NoteImageSheetState extends State<NoteImageSheet> {
  late final _note = TextEditingController(text: widget.initialNote);
  late final _files = List<File>.of(widget.initialImages);
  final _ownedPicks = <String, File>{};
  bool _busy = false;
  static bool _lostChecked = false;
  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid && !_lostChecked) {
      _lostChecked = true;
      _busy = true;
      unawaited(_discardAbandonedPickerResult());
    }
  }

  Future<void> _discardAbandonedPickerResult() async {
    try {
      // No draft/automatic reattachment: unclaimed picker results might have
      // belonged to a different bill, book or account before process death.
      final lost = await ImagePicker().retrieveLostData();
      if (!lost.isEmpty) {
        await LocalNoteImages.discardPickerCopies(
          (lost.files ?? const <XFile>[]).map((x) => File(x.path)),
        );
        if (mounted) setState(() => _problem = '上次选图未保存，请重新选择');
      }
    } on Object {
      /* a missing prior picker result is not a bill error */
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _finish() {
    final retained = _files.map((f) => f.path).toSet();
    final transferred = _ownedPicks.values
        .where((f) => retained.contains(f.path))
        .toList();
    for (final f in transferred) {
      _ownedPicks.remove(f.path);
    }
    Navigator.pop(context, (
      note: _note.text,
      files: List<File>.unmodifiable(_files),
      pickedCopies: transferred,
    ));
  }

  String? _problem;
  @override
  void dispose() {
    unawaited(LocalNoteImages.discardPickerCopies(_ownedPicks.values));
    _note.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    if (_busy || _files.length >= LocalNoteImages.maxImages) return;
    final source = await showTreazureModalSheet<ImageSource>(
      context: context,
      builder: (ctx) => _NotePanel(
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(title: Text('添加图片')),
              ListTile(
                key: const Key('note_choose_gallery'),
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('从相册选择'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
              ListTile(
                key: const Key('note_choose_camera'),
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('拍照'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      final picker = widget.picker ?? ImagePicker();
      final available = LocalNoteImages.maxImages - _files.length;
      final List<XFile> picked;
      if (source == ImageSource.gallery && available > 1) {
        picked = await picker.pickMultiImage(
          limit: available,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 84,
          requestFullMetadata: false,
        );
      } else {
        final x = await picker.pickImage(
          source: source,
          maxWidth: 1920,
          maxHeight: 1920,
          imageQuality: 84,
          requestFullMetadata: false,
        );
        picked = x == null ? [] : [x];
      }
      final cacheFiles = picked.map((x) => File(x.path)).toList();
      if (!mounted) {
        await LocalNoteImages.discardPickerCopies(cacheFiles);
        return;
      }
      for (final f in cacheFiles) {
        _ownedPicks[f.path] = f;
      }
      final accepted = <File>[];
      for (final x in picked.take(available)) {
        final f = File(x.path);
        await LocalNoteImages.validate(f);
        if (!_files.any((old) => old.path == f.path)) accepted.add(f);
      }
      if (mounted) setState(() => _files.addAll(accepted));
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _problem = switch (e.code) {
          'camera_access_denied' ||
          'camera_access_restricted' => '无法使用相机。可以从相册选择，或在系统设置中允许相机访问。',
          'photo_access_denied' ||
          'photo_access_restricted' => '无法访问相册。请检查系统权限，或继续保存文字备注。',
          _ => '无法读取所选图片，请重试或选择其它图片',
        };
      });
    } on FormatException catch (e) {
      if (mounted) setState(() => _problem = e.message);
    } on Object {
      if (mounted) setState(() => _problem = '无法读取所选图片，请重试或选择其它图片');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = TreazureTheme.of(context);
    return _NotePanel(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: t.divider,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                Row(
                  children: [
                    Expanded(child: Text('添加备注', style: t.headlineMd)),
                    TactileButton(
                      key: const Key('note_done'),
                      compact: true,
                      label: '完成',
                      onPressed: _busy ? null : _finish,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: t.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var i = 0; i < _files.length; i++)
                            Stack(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    _files[i],
                                    height: 62,
                                    width: 62,
                                    cacheWidth: 180,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const Icon(Icons.broken_image_outlined),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  top: 0,
                                  child: Semantics(
                                    button: true,
                                    label: '移除第 ${i + 1} 张图片',
                                    child: GestureDetector(
                                      onTap: _busy
                                          ? null
                                          : () => setState(
                                              () => _files.removeAt(i),
                                            ),
                                      child: const CircleAvatar(
                                        radius: 10,
                                        child: Icon(Icons.close, size: 15),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          if (_files.length < LocalNoteImages.maxImages)
                            Semantics(
                              label: '添加图片',
                              button: true,
                              child: InkWell(
                                key: const Key('note_add_image'),
                                onTap: _busy ? null : _add,
                                child: Container(
                                  width: 62,
                                  height: 62,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(10),
                                    color: t.surfaceSunken,
                                  ),
                                  child: const Icon(Icons.add),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const Divider(),
                      TextField(
                        key: const Key('note_editor_text'),
                        controller: _note,
                        minLines: 2,
                        maxLines: 4,
                        decoration: const InputDecoration(
                          hintText: '写点备注…',
                          border: InputBorder.none,
                        ),
                      ),
                      if (_problem != null)
                        Text(
                          _problem!,
                          style: t.labelMd.copyWith(color: t.coralInk),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// No private URL or path is rendered in labels, search, errors or sync.
class SavedNoteImages extends StatefulWidget {
  const SavedNoteImages({
    super.key,
    required this.user,
    required this.book,
    required this.tx,
    required this.version,
    required this.text,
    required this.withoutImages,
  });
  final String user, book, tx, text;
  final Widget withoutImages;
  final int version;
  @override
  State<SavedNoteImages> createState() => _SavedNoteImagesState();
}

class _SavedNoteImagesState extends State<SavedNoteImages> {
  late Future<List<File>> _read = _load();
  Future<List<File>> _load() =>
      LocalNoteImages.instance.list(widget.user, widget.book, widget.tx);
  @override
  void didUpdateWidget(covariant SavedNoteImages old) {
    super.didUpdateWidget(old);
    if (old.tx != widget.tx ||
        old.user != widget.user ||
        old.book != widget.book ||
        old.version != widget.version) {
      _read = _load();
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<List<File>>(
    future: _read,
    builder: (context, snap) {
      if (snap.connectionState != ConnectionState.done ||
          !snap.hasData ||
          snap.data!.isEmpty) {
        return widget.withoutImages;
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final f in snap.data!)
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    f,
                    width: 68,
                    height: 68,
                    cacheWidth: 192,
                    fit: BoxFit.cover,
                    semanticLabel: '本机备注图片',
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
            ],
          ),
          if (widget.text.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(widget.text, style: TreazureTheme.of(context).labelLg),
          ],
        ],
      );
    },
  );
}
