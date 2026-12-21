import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/visits_controller.dart';
import 'visit_form_page.dart';
import 'widgets/visit_card.dart';
import 'widgets/visits_header.dart';

class VisitsPage extends ConsumerStatefulWidget {
  const VisitsPage({super.key});
  @override
  ConsumerState<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends ConsumerState<VisitsPage> {
  Future<void> _addVisit() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => const VisitFormPage()),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Visit saved on this phone.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final visitState = ref.watch(visitsProvider);
    final controller = ref.read(visitsProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('VisitLog'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Demo options',
            onSelected: (value) {
              controller.setDemoFailure(value == 'fail');
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: visitState.demoFailure ? 'success' : 'fail',
                child: Text(
                  visitState.demoFailure
                      ? 'Turn off simulated failure'
                      : 'Simulate sync failure',
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  sliver: SliverList.list(
                    children: [
                      const VisitsHeader(),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'VISITS TODAY  ·  ${visitState.visits.length}',
                              style: text.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: controller.refreshAndSync,
                            icon: const Icon(Icons.sync),
                            label: const Text('Retry'),
                          ),
                        ],
                      ),
                      if (visitState.demoFailure)
                        Text(
                          'Demo sync failure is on. Visits stay on this phone.',
                          style: text.bodyMedium?.copyWith(color: colors.error),
                        ),
                      if (visitState.error != null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            visitState.error!,
                            style: TextStyle(color: colors.error),
                          ),
                        ),
                      if (visitState.loading)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (visitState.visits.isEmpty &&
                          visitState.error == null)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 36),
                          child: Column(
                            children: [
                              Icon(
                                Icons.storefront_outlined,
                                size: 48,
                                color: colors.primary,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'No visits yet today',
                                style: text.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Tap “Log a visit” after you visit a shop.',
                                textAlign: TextAlign.center,
                                style: text.bodyMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 112),
                  sliver: SliverList.builder(
                    itemCount: visitState.loading
                        ? 0
                        : visitState.visits.length,
                    itemBuilder: (context, index) =>
                        VisitCard(visit: visitState.visits[index]),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addVisit,
        icon: const Icon(Icons.add),
        label: const Text('Log a visit'),
      ),
    );
  }
}
