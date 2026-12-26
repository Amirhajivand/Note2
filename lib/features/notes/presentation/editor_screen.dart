import 'dart:io';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../../app/app_state.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/services/image_service.dart';
import '../../../data/models/note.dart';
import '../../../data/models/note_block.dart';
import '../../../data/repositories/note_repository.dart';

class EditorScreen extends StatefulWidget {
  final String? noteId;
  const EditorScreen({super.key, this.noteId});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final _titleCtrl = TextEditingController();
  final _bodyCtrl = TextEditingController();
  final _repo = NoteRepository();
  final _imageService = ImageService();
  Note? _note;
  bool _loading = true;
  String _saveStatus = ''; // '', 'saving', 'saved'
  Timer? _debounce;
  bool _bold = false;
  bool _italic = false;
  List<NoteBlock> _blocks = [];
  int _color = 0xFFFFFFFF;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.noteId == null) {
      setState(() => _loading = false);
      return;
    }
    final n = await _repo.getById(widget.noteId!);
    if (n == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    _note = n;
    _titleCtrl.text = n.title;
    _color = n.color;
    _blocks = List.of(n.content.blocks);
    if (_blocks.isEmpty) {
      _blocks = [const NoteBlock(type: BlockType.paragraph, text: '')];
    }
    // Body text from paragraph/heading blocks joined for simple editing
    _bodyCtrl.text = _blocks
        .where((b) =>
            b.type == BlockType.paragraph ||
            b.type == BlockType.heading ||
            b.type == BlockType.bullet ||
            b.type == BlockType.checklist)
        .map((b) {
      if (b.type == BlockType.checklist) {
        return '${b.checked == true ? "[x]" : "[ ]"} ${b.text ?? ""}';
      }
      if (b.type == BlockType.bullet) return '• ${b.text ?? ""}';
      return b.text ?? '';
    }).join('\n');
    setState(() => _loading = false);
  }

  void _scheduleSave() {
    _debounce?.cancel();
    setState(() => _saveStatus = 'saving');
    _debounce = Timer(const Duration(milliseconds: 600), _doSave);
  }

  Future<void> _doSave() async {
    if (_note == null) return;
    final lines = _bodyCtrl.text.split('\n');
    final blocks = <NoteBlock>[];
    for (final line in lines) {
      if (line.startsWith('[x] ') || line.startsWith('[ ] ')) {
        final checked = line.startsWith('[x]');
        blocks.add(NoteBlock(
          type: BlockType.checklist,
          text: line.substring(4),
          checked: checked,
          bold: _bold ? true : null,
          italic: _italic ? true : null,
        ));
      } else if (line.startsWith('• ')) {
        blocks.add(NoteBlock(
          type: BlockType.bullet,
          text: line.substring(2),
          bold: _bold ? true : null,
          italic: _italic ? true : null,
        ));
      } else {
        blocks.add(NoteBlock(
          type: BlockType.paragraph,
          text: line,
          bold: _bold ? true : null,
          italic: _italic ? true : null,
        ));
      }
    }
    // Preserve image blocks at end
    for (final b in _blocks.where((b) => b.type == BlockType.image)) {
      blocks.add(b);
    }
    _blocks = blocks;
    final content = NoteContent(blocks: blocks);
    final updated = await _repo.autosave(
      _note!,
      title: _titleCtrl.text,
      content: content,
      color: _color,
    );
    _note = updated;
    if (mounted) setState(() => _saveStatus = 'saved');
  }

  Future<void> _addImage() async {
    final picker = ImagePicker();
    final x =
        await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (x == null) return;
    final rel = await _imageService.importImage(File(x.path));
    _blocks = [..._blocks, NoteBlock(type: BlockType.image, imagePath: rel)];
    await _doSave();
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _debounce?.cancel();
    // Final save on exit
    if (_note != null) {
      // fire-and-forget last save
      _doSave();
    }
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final isFa = state.locale.languageCode == 'fa';
    final scheme = Theme.of(context).colorScheme;

    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    String statusText = '';
    if (_saveStatus == 'saving')
      statusText = isFa ? 'در حال ذخیره...' : 'Saving...';
    if (_saveStatus == 'saved') statusText = isFa ? 'ذخیره شد' : 'Saved';

    return Directionality(
      textDirection: isFa ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: Color(_color),
        appBar: AppBar(
          backgroundColor: Color(_color),
          title: Text(statusText,
              style: TextStyle(
                  fontSize: 13,
                  color: scheme.onSurface.withValues(alpha: 0.6))),
          actions: [
            IconButton(
              icon: Icon(_note?.isPinned == true
                  ? Icons.push_pin
                  : Icons.push_pin_outlined),
              onPressed: _note == null
                  ? null
                  : () async {
                      await state.togglePin(_note!);
                      final n = await _repo.getById(_note!.id);
                      setState(() => _note = n);
                    },
            ),
            IconButton(
              icon: const Icon(Icons.palette_outlined),
              onPressed: () => _pickColor(isFa),
            ),
            IconButton(
              icon: const Icon(Icons.image_outlined),
              onPressed: _addImage,
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                if (_note == null) return;
                switch (v) {
                  case 'archive':
                    await state.toggleArchive(_note!);
                    if (context.mounted) Navigator.pop(context);
                    break;
                  case 'delete':
                    await state.softDeleteNote(_note!.id);
                    if (context.mounted) Navigator.pop(context);
                    break;
                  case 'category':
                    await _pickCategory(state, isFa);
                    break;
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'category',
                    child: Text(isFa ? 'دسته‌بندی' : 'Category')),
                PopupMenuItem(
                    value: 'archive', child: Text(isFa ? 'آرشیو' : 'Archive')),
                PopupMenuItem(
                    value: 'delete', child: Text(isFa ? 'حذف' : 'Delete')),
              ],
            ),
          ],
        ),
        body: Column(
          children: [
            // Formatting toolbar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  _fmtBtn(Icons.format_bold, _bold,
                      () => setState(() => _bold = !_bold)),
                  _fmtBtn(Icons.format_italic, _italic,
                      () => setState(() => _italic = !_italic)),
                  IconButton(
                    icon: const Icon(Icons.format_list_bulleted),
                    onPressed: () {
                      final t = _bodyCtrl.text;
                      final sel = _bodyCtrl.selection;
                      final lineStart = t.lastIndexOf('\n', sel.start - 1) + 1;
                      final newText =
                          t.replaceRange(lineStart, lineStart, '• ');
                      _bodyCtrl.value = TextEditingValue(
                        text: newText,
                        selection:
                            TextSelection.collapsed(offset: sel.start + 2),
                      );
                      _scheduleSave();
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.checklist),
                    onPressed: () {
                      final t = _bodyCtrl.text;
                      final sel = _bodyCtrl.selection;
                      final lineStart = t.lastIndexOf('\n', sel.start - 1) + 1;
                      final newText =
                          t.replaceRange(lineStart, lineStart, '[ ] ');
                      _bodyCtrl.value = TextEditingValue(
                        text: newText,
                        selection:
                            TextSelection.collapsed(offset: sel.start + 4),
                      );
                      _scheduleSave();
                    },
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  TextField(
                    controller: _titleCtrl,
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      hintText: isFa ? 'عنوان' : 'Title',
                      border: InputBorder.none,
                      filled: false,
                    ),
                    onChanged: (_) => _scheduleSave(),
                  ),
                  TextField(
                    controller: _bodyCtrl,
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: _bold ? FontWeight.bold : FontWeight.normal,
                      fontStyle: _italic ? FontStyle.italic : FontStyle.normal,
                    ),
                    decoration: InputDecoration(
                      hintText: isFa
                          ? 'یادداشت خود را بنویسید...'
                          : 'Write your note...',
                      border: InputBorder.none,
                      filled: false,
                    ),
                    onChanged: (_) => _scheduleSave(),
                  ),
                  // Image previews
                  ..._blocks
                      .where((b) =>
                          b.type == BlockType.image && b.imagePath != null)
                      .map(
                        (b) => FutureBuilder<String>(
                          future: _imageService.absolutePath(b.imagePath!),
                          builder: (ctx, snap) {
                            if (!snap.hasData) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Image.file(
                                  File(snap.data!),
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, __, ___) =>
                                      const Icon(Icons.broken_image),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _fmtBtn(IconData icon, bool active, VoidCallback onTap) {
    return IconButton(
      icon: Icon(icon,
          color: active ? Theme.of(context).colorScheme.primary : null),
      onPressed: onTap,
    );
  }

  Future<void> _pickColor(bool isFa) async {
    final selected = await showModalBottomSheet<int>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 10,
          runSpacing: 10,
          children: AppConstants.noteColors.map((c) {
            return GestureDetector(
              onTap: () => Navigator.pop(ctx, c),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: c == _color
                        ? Theme.of(context).colorScheme.primary
                        : Colors.grey.shade400,
                    width: c == _color ? 3 : 1,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
    if (selected != null) {
      setState(() => _color = selected);
      await _doSave();
    }
  }

  Future<void> _pickCategory(AppState state, bool isFa) async {
    final selected = await showModalBottomSheet<String?>(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        children: [
          ListTile(
            title: Text(isFa ? 'بدون دسته' : 'No category'),
            onTap: () => Navigator.pop(ctx, ''),
          ),
          ...state.categories.map(
            (c) => ListTile(
              title: Text(c.name),
              leading: CircleAvatar(
                backgroundColor: Color(
                    int.tryParse(c.color.replaceFirst('#', '0xFF')) ??
                        0xFFE91E63),
                radius: 10,
              ),
              onTap: () => Navigator.pop(ctx, c.id),
            ),
          ),
        ],
      ),
    );
    if (selected != null && _note != null) {
      await state.setNoteCategory(
          _note!.id, selected.isEmpty ? null : selected);
      final n = await _repo.getById(_note!.id);
      setState(() => _note = n);
    }
  }
}
