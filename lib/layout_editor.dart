part of 'main.dart';

class _Layouts {
  bool open = false, insert = false, busy = false;
  int? editing, deleting;
  KeyLayout? draft;
  (int, int, int)? slot;
  String? message;

  void edit(KeyLayout? layout, [int? index]) {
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
  ) {
    final child = cap(key, accent, unit);
    if (layouts.draft == null) return child;
    final slot = (side, row, column);
    return GestureDetector(
      key: ValueKey('slot-$side-$row-$column'),
      behavior: HitTestBehavior.opaque,
      onTap: () => refreshLayouts(() {
        layouts.slot = slot;
        layouts.insert = false;
      }),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: layouts.slot == slot
              ? Border.all(color: accent, width: 3)
              : null,
        ),
        child: IgnorePointer(child: child),
      ),
    );
  }

  Widget layoutEditor() {
    final draft = layouts.draft;
    final slot = layouts.slot;
    final row = slot == null ? null : draft!.panels[slot.$1][slot.$2];
    final widths = slot == null ? null : draft!.widths[slot.$1][slot.$2];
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
              key: ValueKey(draft == null ? 'layouts' : 'palette-$slot'),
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
                  const Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'Tap a key on either panel to resize or replace it, insert a key after it or remove it.',
                    ),
                  )
                else ...[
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
                            max: draft.limit(slot.$1, slot.$2, slot.$3),
                            divisions:
                                ((draft.limit(slot.$1, slot.$2, slot.$3) - .5) *
                                        4)
                                    .round(),
                            value: widths[slot.$3] ?? .5,
                            semanticFormatterCallback: (v) =>
                                v < KeyLayout.minWidth ? 'Auto' : '${v}U',
                            onChanged: (value) => refreshLayouts(
                              () => widths[slot.$3] = value < KeyLayout.minWidth
                                  ? null
                                  : value,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 64,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widths[slot.$3] == null
                                  ? 'Auto'
                                  : '${widths[slot.$3]}U',
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Reset width to Auto',
                          icon: const Icon(Icons.restart_alt),
                          onPressed: widths[slot.$3] == null
                              ? null
                              : () => refreshLayouts(
                                  () => widths[slot.$3] = null,
                                ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: [
                      for (final key in availableKeys)
                        OutlinedButton(
                          key: ValueKey('choose-$key'),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(44, 42),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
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
                          child: Text(key),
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
