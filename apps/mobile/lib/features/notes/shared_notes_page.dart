import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:oga/features/notes/family_links_page.dart';
import 'package:oga/features/notes/shared_note_editor_page.dart';
import 'package:oga/features/notes/shared_note_preview_page.dart';
import 'package:oga/features/notes/widgets/note_markdown_content.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SharedNotesPage extends StatefulWidget {
  const SharedNotesPage({super.key, this.isActive = true});

  /// When false, the page is offstage in [MainShell]'s [IndexedStack].
  final bool isActive;

  @override
  State<SharedNotesPage> createState() => _SharedNotesPageState();
}

class _SharedNotesPageState extends State<SharedNotesPage> {
  final _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Sin sesión')));
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final screenPadding = kSanctuaryScreenPadding(context);

    return Scaffold(
      appBar: sanctuaryAppBar(
        context,
        title: 'Notas',
        actions: [
          IconButton(
            tooltip: 'Enlaces útiles',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const FamilyLinksPage()),
              );
            },
            icon: const Icon(Icons.link_rounded),
          ),
        ],
      ),
      floatingActionButton: SanctuaryCreateFab(
        heroTag: 'notes_add_fab',
        label: 'Agregar nota',
        isActive: widget.isActive,
        onPressed: () => _openNoteEditor(context),
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(),
        builder: (context, userSnap) {
          if (!userSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final familyId = userSnap.data!.data()?['activeFamilyId'] as String?;
          if (familyId == null || familyId.isEmpty) {
            return Center(
              child: Padding(
                padding: screenPadding,
                child: Text(
                  'Creá o elegí un hogar para gestionar notas.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }

          final notesRef = FirebaseFirestore.instance
              .collection('families')
              .doc(familyId)
              .collection('sharedNotes');

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: notesRef.orderBy('updatedAt', descending: true).snapshots(),
            builder: (context, notesSnap) {
              if (!notesSnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final docs = notesSnap.data!.docs;
              final filtered = docs.where((doc) {
                final data = doc.data();
                final title = (data['title'] as String? ?? '').toLowerCase();
                final content =
                    (data['content'] as String? ?? '').toLowerCase();
                final query = _searchQuery.toLowerCase();
                if (query.isEmpty) {
                  return true;
                }
                return title.contains(query) || content.contains(query);
              }).toList();

              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: screenPadding.copyWith(top: 8, bottom: 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Buscá ideas, listas y acuerdos que viven con tu hogar.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 12),
                        SearchBar(
                          controller: _searchController,
                          hintText: 'Buscar en tus notas…',
                          leading: Icon(
                            Icons.search_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                          trailing: _searchQuery.isEmpty
                              ? null
                              : [
                                  IconButton(
                                    tooltip: 'Limpiar búsqueda',
                                    onPressed: () {
                                      _searchController.clear();
                                      setState(() => _searchQuery = '');
                                    },
                                    icon: const Icon(Icons.close_rounded),
                                  ),
                                ],
                          onChanged: (value) {
                            setState(() => _searchQuery = value.trim());
                          },
                          elevation: const WidgetStatePropertyAll(6),
                          shape: const WidgetStatePropertyAll(StadiumBorder()),
                          constraints: const BoxConstraints(
                            minHeight: 56,
                            maxHeight: 56,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: screenPadding,
                              child: CozyCard.hero(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.sticky_note_2_outlined,
                                      size: 48,
                                      color: scheme.primary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      _searchQuery.isEmpty
                                          ? 'Todavía no hay notas compartidas.'
                                          : 'No encontramos notas para “$_searchQuery”.',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: screenPadding.copyWith(
                              top: 8,
                              bottom: sanctuaryScrollBottomPadding(context),
                            ),
                            itemCount: filtered.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final doc = filtered[index];
                              return _NoteListTile(
                                doc: doc,
                                onOpen: () => _openNotePreview(
                                  context,
                                  familyId: familyId,
                                  noteDoc: doc,
                                ),
                                onEdit: () =>
                                    _openNoteEditor(context, noteDoc: doc),
                                onDelete: () =>
                                    _deleteNote(context, doc.reference),
                              );
                            },
                          ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _openNotePreview(
    BuildContext context, {
    required String familyId,
    required QueryDocumentSnapshot<Map<String, dynamic>> noteDoc,
  }) async {
    if (!context.mounted) {
      return;
    }
    final data = noteDoc.data();
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => SharedNotePreviewPage(
          familyId: familyId,
          noteRef: noteDoc.reference,
          title: data['title'] as String? ?? '(sin título)',
          content: data['content'] as String? ?? '',
        ),
      ),
    );
  }

  Future<void> _openNoteEditor(
    BuildContext context, {
    QueryDocumentSnapshot<Map<String, dynamic>>? noteDoc,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }

    final user = await FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .get();
    final familyId = user.data()?['activeFamilyId'] as String?;
    if (familyId == null || familyId.isEmpty || !context.mounted) {
      return;
    }

    final currentTitle = noteDoc?.data()['title'] as String? ?? '';
    final currentContent = noteDoc?.data()['content'] as String? ?? '';
    if (!context.mounted) {
      return;
    }
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (ctx) => SharedNoteEditorPage(
          familyId: familyId,
          noteRef: noteDoc?.reference,
          initialTitle: currentTitle,
          initialContent: currentContent,
        ),
      ),
    );
  }

  Future<void> _deleteNote(
    BuildContext context,
    DocumentReference<Map<String, dynamic>> noteRef,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: const Text('Eliminar nota'),
          content: const Text('Esta acción no se puede deshacer.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await noteRef.delete();
    }
  }
}

class _NoteListTile extends StatelessWidget {
  const _NoteListTile({
    required this.doc,
    required this.onOpen,
    required this.onEdit,
    required this.onDelete,
  });

  final QueryDocumentSnapshot<Map<String, dynamic>> doc;
  final VoidCallback onOpen;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = context.emphasizedTextTheme;
    final data = doc.data();
    final title = data['title'] as String? ?? '(sin título)';
    final content = data['content'] as String? ?? '';
    final updatedAt = data['updatedAt'] as Timestamp?;
    final updatedText = updatedAt == null
        ? 'Recién creado'
        : 'Actualizado ${MaterialLocalizations.of(context).formatShortDate(updatedAt.toDate())}';

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  button: true,
                  label: 'Vista previa de nota: $title',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: emphasized.titleMedium),
                      const SizedBox(height: 4),
                      NoteMarkdownContent(
                        text: content,
                        textStyle: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                        linkColor: scheme.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        updatedText,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'edit') {
                    onEdit();
                  } else if (value == 'delete') {
                    onDelete();
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
