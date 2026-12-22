import 'package:flutter/material.dart';

/// Up to five earlier shop names that contain [query], ignoring case and duplicates.
/// An empty [query] gives the most recent shops, as [names] is newest first.
class ShopSuggestions extends StatelessWidget {
  const ShopSuggestions({
    super.key,
    required this.names,
    required this.query,
    required this.onSelected,
  });

  final List<String> names;
  final String query;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final search = query.trim().toLowerCase();
    final seen = <String>{};
    final matches = names
        .where((name) {
          final normalized = name.trim().toLowerCase();
          return normalized.contains(search) && seen.add(normalized);
        })
        .take(5)
        .toList();
    if (matches.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Text(
          search.isEmpty ? 'Recent shops' : 'Previously visited shops',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        for (final name in matches)
          ListTile(
            dense: true,
            leading: const Icon(Icons.storefront_outlined),
            title: Text(name),
            onTap: () => onSelected(name),
          ),
      ],
    );
  }
}
