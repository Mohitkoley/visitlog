import 'package:flutter/material.dart';

import '../../domain/visit.dart';

class VisitCard extends StatelessWidget {
  const VisitCard({super.key, required this.visit, required this.onEdit});
  final Visit visit;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final time = TimeOfDay.fromDateTime(visit.createdAt.toLocal())
        .format(context);
    final statusColor = visit.synced
        ? colors.primary
        : colors.brightness == Brightness.light
        ? const Color(0xFF8A5300)
        : const Color(0xFFFFB95C);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      visit.shop,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    time,
                    style: text.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              if (visit.outcome == 'Follow-up needed')
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.flag_outlined,
                        size: 18,
                        color: colors.onTertiaryContainer,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          visit.outcome,
                          style: text.labelLarge?.copyWith(
                            color: colors.onTertiaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Text(visit.outcome, style: text.bodyMedium),
              if (visit.note.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    visit.note,
                    style: text.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    visit.synced ? Icons.check_circle_outline : Icons.schedule,
                    size: 18,
                    color: statusColor,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      visit.synced
                          ? 'Demo sync complete'
                          : 'Waiting for demo sync',
                      style: text.labelLarge?.copyWith(color: statusColor),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Edit ${visit.shop}',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_outlined),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
