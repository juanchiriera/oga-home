import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:oga/design_system/design_system.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// Estados de stock (producto): hay · queda poco · no hay.
enum StockLevel {
  hay,
  low,
  out;

  String get label => switch (this) {
    StockLevel.hay => 'Hay',
    StockLevel.low => 'Queda poco',
    StockLevel.out => 'No hay',
  };

  static StockLevel parse(String? raw) {
    return StockLevel.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => StockLevel.hay,
    );
  }

  /// Ciclo rápido desde Inicio (tarjeta despensa): hay → queda poco → no hay → hay.
  StockLevel get nextInQuickCycle => switch (this) {
    StockLevel.hay => StockLevel.low,
    StockLevel.low => StockLevel.out,
    StockLevel.out => StockLevel.hay,
  };

  /// Punto de estado en listas: rojo (no hay), amarillo (queda poco), verde (hay).
  Color indicatorDotColor(ColorScheme scheme) => switch (this) {
    StockLevel.out => scheme.error,
    StockLevel.low =>
      scheme.brightness == Brightness.dark
          ? const Color(0xFFFFE082)
          : const Color(0xFFF9A825),
    StockLevel.hay => scheme.secondary,
  };
}

enum StockViewFilter {
  all,
  inStock,
  missing;

  String get label => switch (this) {
    StockViewFilter.all => 'Todos',
    StockViewFilter.inStock => 'En stock',
    StockViewFilter.missing => 'Falta comprar',
  };

  String get compactLabel => switch (this) {
    StockViewFilter.all => 'Todos',
    StockViewFilter.inStock => 'Stock',
    StockViewFilter.missing => 'Falta',
  };
}

/// Candidate shown while typing a new stock item name.
class StockItemCandidate {
  const StockItemCandidate({
    required this.id,
    required this.name,
    required this.level,
  });

  final String id;
  final String name;
  final StockLevel level;
}

class StockListPage extends StatefulWidget {
  const StockListPage({super.key});

  @override
  State<StockListPage> createState() => _StockListPageState();

  static bool _readIncludeLow(Map<String, dynamic>? familyData) {
    final settings = familyData?['settings'];
    if (settings is! Map<String, dynamic>) {
      return false;
    }
    final stock = settings['stock'];
    if (stock is! Map<String, dynamic>) {
      return false;
    }
    return stock['include_low'] == true;
  }

  static bool isInStockLevel(StockLevel level) => level != StockLevel.out;

  static bool isMissingLevel(StockLevel level, {required bool includeLow}) {
    if (level == StockLevel.out) {
      return true;
    }
    return includeLow && level == StockLevel.low;
  }

  static bool matchesFilter(
    StockLevel level, {
    required StockViewFilter filter,
    required bool includeLow,
  }) {
    return switch (filter) {
      StockViewFilter.all => true,
      StockViewFilter.inStock => isInStockLevel(level),
      StockViewFilter.missing => isMissingLevel(level, includeLow: includeLow),
    };
  }

  static Map<StockViewFilter, int> buildFilterCounts(
    Iterable<StockLevel> levels, {
    required bool includeLow,
  }) {
    final counts = <StockViewFilter, int>{
      for (final filter in StockViewFilter.values) filter: 0,
    };
    for (final level in levels) {
      for (final filter in StockViewFilter.values) {
        if (matchesFilter(level, filter: filter, includeLow: includeLow)) {
          counts[filter] = (counts[filter] ?? 0) + 1;
        }
      }
    }
    return counts;
  }

  /// Filters existing pantry items by name (add/search flows).
  static List<StockItemCandidate> matchStockItems(
    String query,
    Iterable<StockItemCandidate> items, {
    int limit = 8,
  }) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty || limit <= 0) {
      return const [];
    }
    final matches = <StockItemCandidate>[];
    for (final item in items) {
      if (item.name.toLowerCase().contains(q)) {
        matches.add(item);
        if (matches.length >= limit) {
          break;
        }
      }
    }
    return matches;
  }

  /// True when the search query has no name matches and can offer create.
  static bool canCreateFromSearch(
    String query,
    Iterable<StockItemCandidate> items,
  ) {
    final q = query.trim();
    if (q.isEmpty) {
      return false;
    }
    return matchStockItems(q, items, limit: 1).isEmpty;
  }

  static Future<void> _showSettings(
    BuildContext context, {
    required DocumentReference<Map<String, dynamic>> familyRef,
    required bool includeLow,
  }) async {
    var localIncludeLow = includeLow;
    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: const Text('Ajustes de stock'),
            content: SwitchListTile(
              value: localIncludeLow,
              contentPadding: EdgeInsets.zero,
              title: const Text('Incluir "queda poco"'),
              subtitle: const Text(
                'También mostrar ítems low en Falta comprar',
              ),
              onChanged: (value) => setLocal(() => localIncludeLow = value),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    if (save != true) {
      return;
    }
    await familyRef.set({
      'settings': {
        'stock': {'include_low': localIncludeLow},
      },
    }, SetOptions(merge: true));
  }

  static Future<void> _createItem({
    required String familyId,
    required String name,
    required StockLevel level,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return;
    }
    await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('stockItems')
        .add({
          'name': trimmed,
          'state': level.name,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
          'clientUpdatedAt': Timestamp.now(),
          'conflictPolicy': 'lww-v1',
        });
  }

  static Future<void> _editItem(
    BuildContext context,
    String familyId,
    String itemId,
    String currentName,
    StockLevel current,
  ) async {
    var name = currentName;
    var level = current;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            title: const Text('Editar ítem'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  initialValue: currentName,
                  decoration: const InputDecoration(labelText: 'Nombre'),
                  onChanged: (v) => name = v,
                ),
                const SizedBox(height: 12),
                Text('Estado', style: Theme.of(ctx).textTheme.labelLarge),
                SegmentedButton<StockLevel>(
                  segments: StockLevel.values
                      .map((e) => ButtonSegment(value: e, label: Text(e.label)))
                      .toList(),
                  selected: {level},
                  onSelectionChanged: (s) => setLocal(() => level = s.first),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Guardar'),
              ),
            ],
          );
        },
      ),
    );
    if (ok != true || name.trim().isEmpty || !context.mounted) {
      return;
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }
    await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('stockItems')
        .doc(itemId)
        .update({
          'name': name.trim(),
          'state': level.name,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
          'clientUpdatedAt': Timestamp.now(),
          'conflictPolicy': 'lww-v1',
        });
  }

  static Future<void> cycleItemState({
    required String familyId,
    required String itemId,
    required StockLevel current,
  }) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return;
    }
    final next = current.nextInQuickCycle;
    await FirebaseFirestore.instance
        .collection('families')
        .doc(familyId)
        .collection('stockItems')
        .doc(itemId)
        .update({
          'state': next.name,
          'updatedAt': FieldValue.serverTimestamp(),
          'updatedBy': uid,
          'clientUpdatedAt': Timestamp.now(),
          'conflictPolicy': 'lww-v1',
        });
  }
}

class _StockListPageState extends State<StockListPage> {
  final _searchController = TextEditingController();
  String _query = '';
  StockLevel _addLevel = StockLevel.hay;
  StockViewFilter _selectedFilter = StockViewFilter.all;

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _query = '';
      _addLevel = StockLevel.hay;
    });
  }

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
    final emphasized = context.emphasizedTextTheme;
    final screenPadding = kSanctuaryScreenPadding(context);

    return Scaffold(
      appBar: sanctuaryAppBar(
        context,
        title: 'Despensa y stock',
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .snapshots(includeMetadataChanges: true),
        builder: (context, userSnap) {
          if (!userSnap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final familyId =
              userSnap.data!.data()?['activeFamilyId'] as String?;
          if (familyId == null || familyId.isEmpty) {
            return Center(
              child: Padding(
                padding: screenPadding,
                child: Text(
                  'Creá o elegí un hogar para ver la despensa.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            );
          }
          final familyRef = FirebaseFirestore.instance
              .collection('families')
              .doc(familyId);
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: familyRef.snapshots(includeMetadataChanges: true),
            builder: (context, familySnap) {
              if (!familySnap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final includeLow = StockListPage._readIncludeLow(
                familySnap.data?.data(),
              );
              final base = familyRef.collection('stockItems');
              final Query<Map<String, dynamic>> query = base.orderBy('name');
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: query.snapshots(includeMetadataChanges: true),
                builder: (context, q) {
                  if (!q.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final docs = q.data!.docs;
                  final parsed = docs
                      .map(
                        (d) => (
                          doc: d,
                          name: d.data()['name'] as String? ?? '(sin nombre)',
                          level: StockLevel.parse(
                            d.data()['state'] as String?,
                          ),
                        ),
                      )
                      .toList();
                  final candidates = parsed
                      .map(
                        (item) => StockItemCandidate(
                          id: item.doc.id,
                          name: item.name,
                          level: item.level,
                        ),
                      )
                      .toList();
                  final counts = StockListPage.buildFilterCounts(
                    parsed.map((item) => item.level),
                    includeLow: includeLow,
                  );
                  final qLower = _query.toLowerCase();
                  final filterOnly = parsed
                      .where(
                        (item) => StockListPage.matchesFilter(
                          item.level,
                          filter: _selectedFilter,
                          includeLow: includeLow,
                        ),
                      )
                      .toList();
                  final filtered = qLower.isEmpty
                      ? filterOnly
                      : filterOnly
                            .where(
                              (item) =>
                                  item.name.toLowerCase().contains(qLower),
                            )
                            .toList();
                  final hasItems = filtered.isNotEmpty;
                  final canCreate = StockListPage.canCreateFromSearch(
                    _query,
                    candidates,
                  );
                  final emptyMessage = _query.isEmpty
                      ? switch (_selectedFilter) {
                          StockViewFilter.all =>
                            'No hay ítems. Buscá arriba para agregar.',
                          StockViewFilter.inStock => 'No hay ítems en stock.',
                          StockViewFilter.missing =>
                            'Nada pendiente para comprar.',
                        }
                      : canCreate
                      ? 'No hay coincidencias para “$_query”.'
                      : 'No hay coincidencias en ${_selectedFilter.label.toLowerCase()}.';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: screenPadding.copyWith(top: 8, bottom: 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SearchBar(
                              controller: _searchController,
                              hintText: 'Buscar o agregar…',
                              leading: Icon(
                                Icons.search_rounded,
                                color: scheme.onSurfaceVariant,
                              ),
                              trailing: _query.isEmpty
                                  ? null
                                  : [
                                      IconButton(
                                        tooltip: 'Limpiar búsqueda',
                                        onPressed: _clearSearch,
                                        icon: const Icon(Icons.close_rounded),
                                      ),
                                    ],
                              onChanged: (v) =>
                                  setState(() => _query = v.trim()),
                              elevation: const WidgetStatePropertyAll(6),
                              shape: const WidgetStatePropertyAll(
                                StadiumBorder(),
                              ),
                              constraints: const BoxConstraints(
                                minHeight: 56,
                                maxHeight: 56,
                              ),
                            ),
                            if (canCreate) ...[
                              const SizedBox(height: 12),
                              _StockCreateFromSearchCard(
                                name: _query,
                                level: _addLevel,
                                onLevelChanged: (level) =>
                                    setState(() => _addLevel = level),
                                onCreate: () async {
                                  await StockListPage._createItem(
                                    familyId: familyId,
                                    name: _query,
                                    level: _addLevel,
                                  );
                                  if (!mounted) {
                                    return;
                                  }
                                  _clearSearch();
                                },
                              ),
                            ],
                            const SizedBox(height: 12),
                            _StockSyncBanner(snapshot: q.data!),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _selectedFilter.label,
                                    style: emphasized.titleMedium,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.tune_rounded),
                                  tooltip: 'Ajustes de stock',
                                  onPressed: () => StockListPage._showSettings(
                                    context,
                                    familyRef: familyRef,
                                    includeLow: includeLow,
                                  ),
                                ),
                              ],
                            ),
                            Text(
                              includeLow
                                  ? 'Falta comprar incluye: no hay + queda poco'
                                  : 'Falta comprar incluye: solo no hay',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (final filter in StockViewFilter.values)
                                  FilterChip(
                                    label: Text(
                                      '${filter.compactLabel} ${counts[filter] ?? 0}',
                                    ),
                                    selected: _selectedFilter == filter,
                                    onSelected: (selected) {
                                      if (selected) {
                                        setState(
                                          () => _selectedFilter = filter,
                                        );
                                      }
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ),
                      Expanded(
                        child: hasItems
                            ? ListView.separated(
                                padding: screenPadding.copyWith(
                                  top: 8,
                                  bottom: sanctuaryScrollBottomPadding(
                                    context,
                                  ),
                                ),
                                itemCount:
                                    filtered.length +
                                    (_query.isNotEmpty &&
                                            filtered.length !=
                                                filterOnly.length
                                        ? 1
                                        : 0),
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, index) {
                                  if (index >= filtered.length) {
                                    return Text(
                                      'Mostrando ${filtered.length} de ${filterOnly.length} '
                                      'en ${_selectedFilter.label.toLowerCase()}.',
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    );
                                  }
                                  final item = filtered[index];
                                  final d = item.doc;
                                  final name = item.name;
                                  final level = item.level;
                                  return StockItemTile(
                                    name: name,
                                    level: level,
                                    onTap: () => StockListPage._editItem(
                                      context,
                                      familyId,
                                      d.id,
                                      name,
                                      level,
                                    ),
                                    onDelete: () => base.doc(d.id).delete(),
                                  );
                                },
                              )
                            : Center(
                                child: Padding(
                                  padding: screenPadding,
                                  child: CozyCard.hero(
                                    child: Text(
                                      emptyMessage,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.bodyLarge
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}

class _StockCreateFromSearchCard extends StatelessWidget {
  const _StockCreateFromSearchCard({
    required this.name,
    required this.level,
    required this.onLevelChanged,
    required this.onCreate,
  });

  final String name;
  final StockLevel level;
  final ValueChanged<StockLevel> onLevelChanged;
  final Future<void> Function() onCreate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return CozyCard(
      key: const Key('stock-create-from-search'),
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Agregar “$name”',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'No está en la despensa. Elegí el estado y agregalo.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          Text('Estado', style: theme.textTheme.labelLarge),
          const SizedBox(height: 8),
          SegmentedButton<StockLevel>(
            segments: StockLevel.values
                .map((e) => ButtonSegment(value: e, label: Text(e.label)))
                .toList(),
            selected: {level},
            onSelectionChanged: (s) => onLevelChanged(s.first),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const Key('stock-create-from-search-button'),
            onPressed: onCreate,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Agregar'),
          ),
        ],
      ),
    );
  }
}

class _StockSyncBanner extends StatelessWidget {
  const _StockSyncBanner({required this.snapshot});

  final QuerySnapshot<Map<String, dynamic>> snapshot;

  @override
  Widget build(BuildContext context) {
    final status = _StockSyncStatus.fromSnapshot(snapshot);
    if (status == _StockSyncStatus.synced) {
      return const SizedBox.shrink();
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final tone = status.tone(scheme);
    return CozyCard(
      color: scheme.surfaceContainerLow,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  status.label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: tone,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  status.message,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StockItemTile extends StatelessWidget {
  const StockItemTile({
    super.key,
    required this.name,
    required this.level,
    required this.onTap,
    required this.onDelete,
  });

  final String name;
  final StockLevel level;
  final Future<void> Function() onTap;
  final Future<void> Function() onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final emphasized = context.emphasizedTextTheme;
    final dot = level.indicatorDotColor(scheme);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: const Key('stock-item-tile'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainer,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.inventory_2_outlined,
                  color: scheme.onSurfaceVariant,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: emphasized.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dot,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          level.label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                key: const Key('stock-item-menu'),
                onSelected: (action) async {
                  if (action == 'edit') {
                    await onTap();
                  } else if (action == 'delete') {
                    await onDelete();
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

enum _StockSyncStatus {
  synced,
  pendingUpload,
  showingCachedData;

  static _StockSyncStatus fromSnapshot(QuerySnapshot<Map<String, dynamic>> s) {
    if (s.metadata.hasPendingWrites) {
      return _StockSyncStatus.pendingUpload;
    }
    if (s.metadata.isFromCache) {
      return _StockSyncStatus.showingCachedData;
    }
    return _StockSyncStatus.synced;
  }

  String get label => switch (this) {
    _StockSyncStatus.synced => '',
    _StockSyncStatus.pendingUpload => 'Pendiente de sincronizar',
    _StockSyncStatus.showingCachedData => 'Mostrando datos offline',
  };

  String get message => switch (this) {
    _StockSyncStatus.synced => '',
    _StockSyncStatus.pendingUpload =>
      'Hay cambios locales que se enviarán al reconectar.',
    _StockSyncStatus.showingCachedData =>
      'Estás viendo la última versión local disponible.',
  };

  Color tone(ColorScheme scheme) => switch (this) {
    _StockSyncStatus.synced => scheme.secondary,
    _StockSyncStatus.pendingUpload => scheme.tertiary,
    _StockSyncStatus.showingCachedData => scheme.onSurfaceVariant,
  };
}
