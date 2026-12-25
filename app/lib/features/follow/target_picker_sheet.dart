import 'package:flutter/material.dart';

import '../../core/tracking/follow_models.dart';

/// Opens a searchable modal bottom sheet covering all 80 COCO follow targets.
Future<TargetClass?> showFollowTargetPicker(
  BuildContext context, {
  required TargetClass current,
}) {
  return showModalBottomSheet<TargetClass>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FollowTargetPickerSheet(current: current),
  );
}

class _FollowTargetPickerSheet extends StatefulWidget {
  const _FollowTargetPickerSheet({required this.current});

  final TargetClass current;

  @override
  State<_FollowTargetPickerSheet> createState() =>
      _FollowTargetPickerSheetState();
}

class _FollowTargetPickerSheetState extends State<_FollowTargetPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _select(TargetClass target) {
    Navigator.of(context).pop(target);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final trimmed = _query.trim();
    final isSearching = trimmed.isNotEmpty;
    final filtered = isSearching
        ? TargetClass.search(trimmed)
        : const <TargetClass>[];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
        child: SizedBox(
          height: media.size.height * 0.78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '选择跟随目标（COCO 80 类）',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        '当前：${widget.current.label}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  key: const Key('follow_target_search_field'),
                  controller: _searchController,
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    hintText: '搜索中文、英文或别名（如：球、瓶子、car、bag）',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    suffixIcon: isSearching
                        ? IconButton(
                            tooltip: '清空搜索',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: isSearching
                    ? _buildSearchResults(filtered)
                    : _buildCategorizedList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSearchResults(List<TargetClass> matches) {
    if (matches.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            '未找到匹配目标（当前模型支持 COCO 80 类）',
            style: TextStyle(color: Colors.grey.shade600),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      itemCount: matches.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
            child: Text(
              '找到 ${matches.length} 个匹配目标',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
          );
        }
        final target = matches[index - 1];
        return _buildTargetTile(target, showCategory: true);
      },
    );
  }

  Widget _buildCategorizedList() {
    final grouped = <String, List<TargetClass>>{};
    for (final target in TargetClass.values) {
      grouped.putIfAbsent(target.category, () => <TargetClass>[]).add(target);
    }

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: Text(
          '常用目标',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final target in TargetClass.quickPresets)
              ChoiceChip(
                label: Text(target.label),
                selected: target == widget.current,
                onSelected: (_) => _select(target),
              ),
          ],
        ),
      ),
      const Divider(height: 1),
    ];

    for (final category in TargetClass.categoryOrder) {
      final items = grouped[category];
      if (items == null || items.isEmpty) continue;
      children.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text(
            '$category（${items.length}）',
            style: TextStyle(
              fontSize: 12,
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
      for (final target in items) {
        children.add(_buildTargetTile(target));
      }
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: children,
    );
  }

  Widget _buildTargetTile(TargetClass target, {bool showCategory = false}) {
    final selected = target == widget.current;
    final subtitle = showCategory
        ? '${target.wire} · ${target.category}'
        : target.wire;
    return ListTile(
      key: ValueKey<String>('follow_target_option_${target.wire}'),
      dense: true,
      selected: selected,
      title: Text(
        target.label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: selected ? const Icon(Icons.check_circle) : null,
      onTap: () => _select(target),
    );
  }
}
