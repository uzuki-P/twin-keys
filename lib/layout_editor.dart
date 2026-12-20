part of 'main.dart';

class _Layouts {
  bool open = false, insert = false, busy = false;
  int? editing, deleting;
  KeyLayout? draft;
  final selected = <KeySlot>{};
  bool multi = false;
  KeySlot? get slot => selected.lastOrNull;
  set slot(KeySlot? value) {
    selected.clear();
    if (value != null) selected.add(value);
  }

  int? gripPointer;
  double startX = 0, startWidth = 0;
  Map<KeySlot, double?> originalWidths = {};

  void dragWidth(double delta) {
    final layout = draft!;
    if (selected.length != originalWidths.length ||
        !selected.every(originalWidths.containsKey)) {
      return;
    }
    final target = startWidth + delta;
    final limit = layout.groupLimit(selected);
    // Auto keys can already be wider than the largest fixed width.
    if (delta.abs() < .125 || (startWidth >= limit && target >= limit)) {
      for (final (i, r, k) in selected) {
        layout.widths[i][r][k] = originalWidths[(i, r, k)];
      }
    } else {
      resize(target);
    }
  }

  void resize(double? width) {
    final layout = draft!;
    final value = width == null
        ? null
        : ((width * 4).round() / 4).clamp(
            KeyLayout.minWidth,
            layout.groupLimit(selected),
          );
    for (final (i, r, k) in selected) {
      layout.widths[i][r][k] = value;
    }
  }

  String? message;

  void edit(KeyLayout? layout, [int? index]) {
    gripPointer = null;
    originalWidths.clear();
    multi = false;
    draft = layout;
    editing = index;
    slot = null;
    insert = false;
    deleting = null;
    message = null;
  }
}

extension _LayoutControls on _BoardState {
  Future<void> transferLayout({bool export = false}) async {
    if (layouts.busy) return;
    refreshLayouts(() {
      layouts.busy = true;
      layouts.message = null;
    });
    try {
      final path = await bridge.invokeMethod<String>('layoutFile', export);
      if (!mounted || path == null) return;
      final file = File(path);
      if (export) {
        (o.layout ?? KeyLayout.standard('Standard')).write(file);
        layouts.message = 'Layout exported.';
      } else {
        final imported = KeyLayout.read(file);
        o.layouts.add(
          imported.copy(
            o.uniqueName(
              imported.name == 'Standard' ? 'Custom' : imported.name,
            ),
          ),
        );
        o.selectedLayout = o.layouts.length - 1;
        save();
        layouts.message = 'Layout imported.';
      }
    } on FormatException {
      layouts.message = 'Invalid layout. Select a Twin Keys JSON file.';
    } on FileSystemException {
      layouts.message = 'Cannot access that file. Choose another location.';
    } on PlatformException {
      layouts.message = 'Windows could not open the file picker.';
    } finally {
      if (mounted) refreshLayouts(() => layouts.busy = false);
    }
  }

  Widget customCap(
    int side,
    int row,
    int column,
    String key,
    Color accent,
    double unit,
    double unitX,
    double width, {
    int rowLength = 7,
  }) {
    final child = cap(
      key,
      accent,
      unit,
      side: side,
      row: row,
      column: column,
      rowLength: rowLength,
    );
    final draft = layouts.draft;
    if (draft == null) return child;
    final slot = (side, row, column);
    final selected = layouts.selected.contains(slot);
    final face = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => refreshLayouts(() {
        if (!layouts.multi) {
          layouts.slot = slot;
        } else if (!layouts.selected.remove(slot)) {
          layouts.selected.add(slot);
        }
        layouts.insert = false;
      }),
      child: IgnorePointer(child: child),
    );
    bool accepts((KeyLayout, KeySlot) data) =>
        !layouts.multi &&
        layouts.draft == draft &&
        data.$1 == draft &&
        draft.canSwap(data.$2, slot);
    return DragTarget<(KeyLayout, KeySlot)>(
      key: ValueKey('slot-$side-$row-$column'),
      onWillAcceptWithDetails: (d) => accepts(d.data),
      onAcceptWithDetails: (d) => refreshLayouts(() {
        if (!accepts(d.data)) {
          return;
        }
        draft.swap(d.data.$2, slot);
        layouts.slot = slot;
        layouts.insert = false;
      }),
      builder: (context, accepted, rejected) => Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: accepted.isNotEmpty ? accent.withValues(alpha: .35) : null,
              border:
                  rejected.any((s) => s is (KeyLayout, KeySlot) && s.$2 != slot)
                  ? Border.all(color: Colors.redAccent, width: 2)
                  : selected || accepted.isNotEmpty
                  ? Border.all(color: accent, width: 3)
                  : null,
            ),
            child: layouts.multi
                ? face
                : Draggable<(KeyLayout, KeySlot)>(
                    data: (draft, slot),
                    maxSimultaneousDrags: 1,
                    feedback: Material(
                      color: accent,
                      elevation: 4,
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: unitX * width,
                        height: unit,
                        child: Center(
                          child: FittedBox(
                            child: Text(
                              key,
                              style: TextStyle(
                                color: base,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    childWhenDragging: Opacity(
                      opacity: .35,
                      child: IgnorePointer(child: child),
                    ),
                    child: face,
                  ),
          ),
          if (selected && !layouts.insert)
            Positioned(
              top: 0,
              bottom: 0,
              right: side == 0 ? 0 : null,
              left: side == 1 ? 0 : null,
              width: min(20, unitX * width * .4),
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeLeftRight,
                child: Listener(
                  key: ValueKey('resize-$side-$row-$column'),
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    if (layouts.gripPointer != null) return;
                    layouts.gripPointer = e.pointer;
                    layouts.startX = e.position.dx;
                    layouts.startWidth = width;
                    layouts.originalWidths = {
                      for (final s in layouts.selected) s: draft.widthAt(s),
                    };
                  },
                  onPointerMove: (e) {
                    if (e.pointer != layouts.gripPointer ||
                        layouts.draft != draft ||
                        !layouts.selected.contains(slot)) {
                      return;
                    }
                    final delta = (e.position.dx - layouts.startX) / unitX;
                    refreshLayouts(
                      () => layouts.dragWidth(side == 0 ? delta : -delta),
                    );
                  },
                  onPointerUp: (e) {
                    if (e.pointer != layouts.gripPointer) return;
                    layouts.gripPointer = null;
                    layouts.originalWidths.clear();
                  },
                  onPointerCancel: (e) {
                    if (e.pointer != layouts.gripPointer) return;
                    if (layouts.draft == draft &&
                        layouts.selected.contains(slot)) {
                      refreshLayouts(() => layouts.dragWidth(0));
                    }
                    layouts.gripPointer = null;
                    layouts.originalWidths.clear();
                  },
                  child: Align(
                    alignment: side == 0
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      width: 10,
                      height: 26,
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(Icons.drag_indicator, size: 10, color: base),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget layoutEditor(BuildContext context) {
    final draft = layouts.draft;
    final slot = layouts.slot;
    final row = slot == null ? null : draft!.panels[slot.$1][slot.$2];
    final widths = slot == null ? null : draft!.widths[slot.$1][slot.$2];
    final limit = draft?.groupLimit(layouts.selected) ?? KeyLayout.maxWidth;
    final values = layouts.selected.map((s) => draft!.widthAt(s)).toSet();
    final mixed = values.length > 1;
    final current = mixed ? null : values.firstOrNull;
    final keyCounts = <String, int>{};
    if (draft != null) {
      for (final panel in draft.panels) {
        for (final keys in panel) {
          for (final key in keys) {
            keyCounts[key] = (keyCounts[key] ?? 0) + 1;
          }
        }
      }
    }
    String? keyStatus(String key) {
      if (draft == null || slot == null || layouts.multi) return null;
      final count = keyCounts[key] ?? 0;
      final selectedKey = row?[slot.$3];
      final duplicate = count > (key == selectedKey ? 1 : 0);
      if (duplicate) return 'Duplicate';
      if (count == 0) return 'Missing';
      return null;
    }
    void select(int index) {
      cancel();
      refreshLayouts(() {
        layouts.edit(null);
        o.selectedLayout = index;
      });
      save();
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: draft == null ? 'Back to settings' : 'Cancel edit',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => refreshLayouts(() {
                  layouts.open = draft != null;
                  layouts.edit(null);
                }),
              ),
              Expanded(
                child: Text(
                  draft?.name ?? 'Layouts',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (draft != null) ...[
                FilterChip(
                  label: const Text('Select'),
                  selected: layouts.multi,
                  onSelected: (value) => refreshLayouts(() {
                    layouts.multi = value;
                    layouts.insert = false;
                    if (!value) layouts.slot = layouts.selected.lastOrNull;
                  }),
                ),
                const SizedBox(width: 8),
              ],
              if (draft != null)
                FilledButton(
                  onPressed: () {
                    final index = layouts.editing ?? o.layouts.length;
                    if (index == o.layouts.length) {
                      o.layouts.add(draft);
                    } else {
                      o.layouts[index] = draft;
                    }
                    select(index);
                  },
                  child: const Text('Save'),
                ),
            ],
          ),
          Expanded(
            child: ListView(
              key: ValueKey(
                draft == null ? 'layouts' : 'palette-$slot-${layouts.multi}',
              ),
              children: [
                if (warning != null) Text(warning!),
                if (layouts.message != null)
                  Text(layouts.message!, style: TextStyle(color: mint)),
                if (draft == null) ...[
                  Wrap(
                    spacing: 6,
                    children: [
                      FilledButton.tonalIcon(
                        onPressed: () {
                          cancel();
                          refreshLayouts(() {
                            final name = o.uniqueName('Custom');
                            layouts.edit(
                              o.layout?.copy(name) ?? KeyLayout.standard(name),
                            );
                          });
                        },
                        icon: const Icon(Icons.add),
                        label: const Text('New'),
                      ),
                      TextButton(
                        onPressed: () => transferLayout(),
                        child: const Text('Import'),
                      ),
                      TextButton(
                        onPressed: () => transferLayout(export: true),
                        child: const Text('Export'),
                      ),
                    ],
                  ),
                  for (int i = -1; i < o.layouts.length; i++)
                    if (i >= 0 && layouts.deleting == i)
                      Wrap(
                        children: [
                          TextButton(
                            onPressed: () =>
                                refreshLayouts(() => layouts.deleting = null),
                            child: const Text('Cancel'),
                          ),
                          TextButton(
                            onPressed: () {
                              o.layouts.removeAt(i);
                              select(
                                o.selectedLayout == i
                                    ? -1
                                    : o.selectedLayout > i
                                    ? o.selectedLayout - 1
                                    : o.selectedLayout,
                              );
                            },
                            child: const Text('Confirm delete'),
                          ),
                        ],
                      )
                    else
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          o.selectedLayout == i
                              ? Icons.radio_button_checked
                              : Icons.radio_button_off,
                          color: o.selectedLayout == i ? mint : null,
                        ),
                        title: Text(
                          i < 0 ? 'Standard' : o.layouts[i].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap: () => select(i),
                        trailing: i < 0
                            ? null
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Edit layout',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () {
                                      cancel();
                                      refreshLayouts(
                                        () => layouts.edit(
                                          o.layouts[i].copy(o.layouts[i].name),
                                          i,
                                        ),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    tooltip: 'Delete layout',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => refreshLayouts(
                                      () => layouts.deleting = i,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                ] else if (slot == null || row == null || widths == null)
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(
                      layouts.multi
                          ? 'Tap keys on either panel to resize them together.'
                          : 'Drag a key onto another to swap them. Tap a key and drag its grip to resize it. Use Select to resize several keys.',
                    ),
                  )
                else ...[
                  if (layouts.multi)
                    Row(
                      children: [
                        Expanded(
                          child: Text('${layouts.selected.length} selected'),
                        ),
                        TextButton(
                          onPressed: () =>
                              refreshLayouts(() => layouts.slot = null),
                          child: const Text('Clear'),
                        ),
                      ],
                    )
                  else
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      children: [
                        Text(
                          row[slot.$3],
                          style: TextStyle(
                            color: mint,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('Replace'),
                          selected: !layouts.insert,
                          onSelected: (_) =>
                              refreshLayouts(() => layouts.insert = false),
                        ),
                        ChoiceChip(
                          label: const Text('Insert'),
                          selected: layouts.insert,
                          onSelected:
                              row.length >= (slot.$1 == 0 ? 7 : 9) ||
                                  draft.limit(slot.$1, slot.$2, -1) <
                                      KeyLayout.minWidth
                              ? null
                              : (_) =>
                                    refreshLayouts(() => layouts.insert = true),
                        ),
                        IconButton(
                          tooltip: 'Remove key',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: row.length == 1
                              ? null
                              : () => refreshLayouts(() {
                                  row.removeAt(slot.$3);
                                  widths.removeAt(slot.$3);
                                  layouts.slot = null;
                                }),
                        ),
                      ],
                    ),
                  if (!layouts.insert)
                    Row(
                      children: [
                        const Text('Width'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Slider(
                            // The first stop restores automatic sizing.
                            min: .5,
                            max: limit,
                            divisions: ((limit - .5) * 4).round(),
                            value: current ?? .5,
                            semanticFormatterCallback: (v) =>
                                v < KeyLayout.minWidth ? 'Auto' : '${v}U',
                            onChanged: (v) => refreshLayouts(
                              () => layouts.resize(
                                v < KeyLayout.minWidth ? null : v,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              mixed
                                  ? 'Mixed'
                                  : current == null
                                  ? 'Auto'
                                  : '${current}U',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Reset width to Auto',
                          icon: const Icon(Icons.restart_alt),
                          onPressed: !mixed && current == null
                              ? null
                              : () =>
                                    refreshLayouts(() => layouts.resize(null)),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  if (layouts.multi)
                    const Text(
                      'Drag a selected grip or adjust Width to resize all selected keys.',
                    )
                  else
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        for (final key in availableKeys)
                          Builder(
                            builder: (context) {
                              final status = keyStatus(key);
                              final statusColor = status == 'Duplicate'
                                  ? Theme.of(context).colorScheme.error
                                  : mint;
                              return OutlinedButton(
                                key: ValueKey('choose-$key'),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(60, 48),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => refreshLayouts(() {
                                  if (layouts.insert) {
                                    row.insert(slot.$3 + 1, key);
                                    widths.insert(slot.$3 + 1, null);
                                    layouts.slot = (slot.$1, slot.$2, slot.$3 + 1);
                                    layouts.insert = false;
                                  } else {
                                    row[slot.$3] = key;
                                  }
                                }),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(key),
                                    if (status != null)
                                      Text(
                                        status,
                                        style: TextStyle(
                                          color: statusColor,
                                          fontSize: 9,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
