import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/notes/widgets/note_markdown_editor_toolbar.dart';
import 'package:flutter/material.dart';

/// Full-screen editor for a shared family note (aligned with recipe detail flow).
///
/// Controllers live in [State] so text survives device rotation.
class SharedNoteEditorPage extends StatefulWidget {
  const SharedNoteEditorPage({
    super.key,
    required this.familyId,
    this.noteRef,
    this.initialTitle = '',
    this.initialContent = '',
  });

  final String familyId;
  final DocumentReference<Map<String, dynamic>>? noteRef;
  final String initialTitle;
  final String initialContent;

  @override
  State<SharedNoteEditorPage> createState() => _SharedNoteEditorPageState();
}

class _SharedNoteEditorPageState extends State<SharedNoteEditorPage> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final FocusNode _contentFocusNode;
  TextSelection _lastContentSelection = const TextSelection.collapsed(
    offset: 0,
  );
  bool _saving = false;

  void _syncContentSelection() {
    final s = _contentController.selection;
    final len = _contentController.text.length;
    if (s.isValid && s.start <= len && s.end <= len) {
      _lastContentSelection = s;
    }
  }

  TextSelection _resolveContentSelection() {
    final len = _contentController.text.length;
    var s = _contentController.selection;
    if (!s.isValid || s.start > len || s.end > len) {
      s = _lastContentSelection;
    }
    if (!s.isValid || s.start > len || s.end > len) {
      return TextSelection.collapsed(offset: len);
    }
    return s;
  }

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _contentController = TextEditingController(text: widget.initialContent);
    _contentFocusNode = FocusNode();
    _contentController.addListener(_syncContentSelection);
    _syncContentSelection();
  }

  @override
  void dispose() {
    _contentController.removeListener(_syncContentSelection);
    _titleController.dispose();
    _contentController.dispose();
    _contentFocusNode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final content = _contentController.text;
    if (title.isEmpty || content.trim().isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Necesitás un título y contenido para guardar.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final payload = <String, dynamic>{
        'title': title,
        'content': content,
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (widget.noteRef == null) {
        await FirebaseFirestore.instance
            .collection('families')
            .doc(widget.familyId)
            .collection('sharedNotes')
            .add({...payload, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await widget.noteRef!.update(payload);
      }
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('No se pudo guardar: $e')));
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  String get _appBarTitle {
    if (widget.noteRef == null) {
      return 'Nueva nota';
    }
    final initial = widget.initialTitle.trim();
    return initial.isEmpty ? 'Editar nota' : initial;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final screenPadding = kSanctuaryScreenPadding(context);

    return Scaffold(
      appBar: sanctuaryAppBar(context, title: _appBarTitle),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          screenPadding.left,
          16,
          screenPadding.right,
          24,
        ),
        children: [
          TextField(
            controller: _titleController,
            autofocus: widget.noteRef == null && widget.initialTitle.isEmpty,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(labelText: 'Título'),
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Contenido',
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          NoteMarkdownEditorToolbar(
            controller: _contentController,
            focusNode: _contentFocusNode,
            resolveSelection: _resolveContentSelection,
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _contentController,
            focusNode: _contentFocusNode,
            minLines: 14,
            maxLines: 24,
            keyboardType: TextInputType.multiline,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText:
                  'Podés escribir Markdown o usar la barra de arriba (negrita, listas, enlaces…)',
              alignLabelWithHint: true,
            ),
            style: theme.textTheme.bodyLarge?.copyWith(height: 1.45),
          ),
        ],
      ),
      bottomNavigationBar: Material(
        color: scheme.surfaceContainer,
        elevation: 3,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              screenPadding.left,
              12,
              screenPadding.right,
              12,
            ),
            child: OverflowBar(
              alignment: MainAxisAlignment.end,
              spacing: 8,
              overflowAlignment: OverflowBarAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: _saving
                      ? SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: scheme.onPrimary,
                          ),
                        )
                      : const Text('Guardar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
