import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/visits_controller.dart';
import '../domain/visit.dart';
import 'visit_form_page.dart';
import 'widgets/visit_card.dart';
import 'widgets/visits_header.dart';
import 'services/visit_guide_manager.dart';

class VisitsPage extends ConsumerStatefulWidget {
  const VisitsPage({super.key});
  @override
  ConsumerState<VisitsPage> createState() => _VisitsPageState();
}

class _VisitsPageState extends ConsumerState<VisitsPage>
    with SingleTickerProviderStateMixin {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  late final _tabs = TabController(length: 4, vsync: this);
  String _filter = 'All';
  bool _retrying = false;
  late final VisitGuideManager _guideManager;

  @override
  void initState() {
    super.initState();
    _guideManager = VisitGuideManager(context, _scroll, _visitSaved);
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    _tabs.dispose();
    _guideManager.dispose();
    super.dispose();
  }

  Future<void> _addVisit([Visit? visit]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => VisitFormPage(visit: visit)),
    );
    if (saved == true && mounted) _visitSaved(visit);
  }

  void _visitSaved([Visit? visit]) {
    // A new visit must not be hidden by an earlier search or filter.
    if (visit == null) _clearFilters();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          visit == null
              ? (kIsWeb
                    ? 'Visit saved in this browser.'
                    : 'Visit saved on this phone.')
              : (kIsWeb
                    ? 'Changes saved in this browser.'
                    : 'Changes saved on this phone.'),
        ),
      ),
    );
  }

  void _clearFilters() => setState(() {
    _search.clear();
    _filter = 'All';
    _tabs.index = 0;
  });

  Future<void> _retry() async {
    setState(() => _retrying = true);
    await ref.read(visitsProvider.notifier).refreshAndSync();
    if (!mounted) return;
    setState(() => _retrying = false);
    final state = ref.read(visitsProvider);
    if (state.error != null) return; // Already shown above the list.
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            state.waiting == 0
                ? 'Demo sync complete.'
                : '${_visitCount(state.waiting)} still waiting for demo sync.',
          ),
        ),
      );
  }

  static String _visitCount(int count) =>
      count == 1 ? '1 visit' : '$count visits';

  @override
  Widget build(BuildContext context) {
    final visitState = ref.watch(visitsProvider);
    final controller = ref.read(visitsProvider.notifier);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final query = _search.text.trim().toLowerCase();
    final visibleVisits = visitState.visits.where((visit) {
      final matchesSearch = visit.shop.toLowerCase().contains(query);
      final matchesFilter = switch (_filter) {
        'Follow-up needed' => visit.outcome == 'Follow-up needed',
        'Shop closed' => visit.outcome == 'Shop closed',
        'Waiting for sync' => !visit.synced,
        _ => true,
      };
      return matchesSearch && matchesFilter;
    }).toList();
    final total = visitState.visits.length;
    final countLabel = visitState.loading
        ? 'Loading visits…'
        : total == 0 && visitState.error != null
        ? 'Visits not loaded'
        : query.isNotEmpty || _filter != 'All'
        ? '${visibleVisits.length} of ${_visitCount(total)} today'
        : '${_visitCount(total)} today';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Today’s visits'),
        actions: [
          IconButton(
            tooltip: 'Show app guide',
            onPressed: MediaQuery.viewInsetsOf(context).bottom > 0
                ? null
                : _guideManager.startGuide,
            icon: const Icon(Icons.help_outline),
          ),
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
              controller: _scroll,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const VisitsHeader(),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    countLabel,
                                    style: text.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: colors.onSurfaceVariant,
                                    ),
                                  ),
                                  if (visitState.olderPending > 0)
                                    Text(
                                      '${visitState.olderPending} older waiting for demo sync',
                                      style: text.bodyMedium?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            _guideManager.guide.step(
                              _guideManager.guide.retry,
                              'Retry demo sync.',
                              TextButton.icon(
                                onPressed:
                                    _retrying ||
                                        (visitState.waiting == 0 &&
                                            visitState.error == null)
                                    ? null
                                    : _retry,
                                icon: const Icon(Icons.sync),
                                label: Text(_retrying ? 'Syncing…' : 'Retry'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _guideManager.guide.step(
                          _guideManager.guide.search,
                          'Find a shop by name.',
                          TextField(
                            controller: _search,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              labelText: 'Search shops',
                              hintText: 'Enter a shop name',
                              prefixIcon: const Icon(Icons.search),
                              border: const OutlineInputBorder(),
                              suffixIcon: _search.text.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: 'Clear search',
                                      onPressed: () => setState(_search.clear),
                                      icon: const Icon(Icons.close),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _guideManager.guide.step(
                          _guideManager.guide.filters,
                          'Filter today’s visits.',
                          TabBar(
                            controller: _tabs,
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                            ),
                            onTap: (index) => setState(
                              () => _filter = const [
                                'All',
                                'Follow-up needed',
                                'Shop closed',
                                'Waiting for sync',
                              ][index],
                            ),
                            tabs: const [
                              Tab(text: 'All'),
                              Tab(text: 'Follow-up'),
                              Tab(text: 'Closed'),
                              Tab(text: 'Waiting'),
                            ],
                          ),
                        ),
                        if (visitState.demoFailure)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              kIsWeb
                                  ? 'Demo sync failure is on. Visits stay in this browser.'
                                  : 'Demo sync failure is on. Visits stay on this phone.',
                              style: text.bodyMedium?.copyWith(
                                color: colors.error,
                              ),
                            ),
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
                        else if (visibleVisits.isEmpty &&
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
                                  visitState.visits.isEmpty
                                      ? 'No visits yet today'
                                      : 'No matching visits',
                                  style: text.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  visitState.visits.isEmpty
                                      ? 'Tap “Log a visit” after you visit a shop.'
                                      : 'Try another search or filter.',
                                  textAlign: TextAlign.center,
                                  style: text.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                                if (visitState.visits.isNotEmpty)
                                  TextButton(
                                    onPressed: _clearFilters,
                                    child: const Text(
                                      'Clear search and filters',
                                    ),
                                  ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 112),
                  sliver: SliverList.builder(
                    itemCount: visitState.loading ? 0 : visibleVisits.length,
                    itemBuilder: (context, index) => VisitCard(
                      visit: visibleVisits[index],
                      onEdit: () => _addVisit(visibleVisits[index]),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: MediaQuery.viewInsetsOf(context).bottom > 0
          ? null
          : _guideManager.guide.step(
              _guideManager.guide.add,
              'Next: learn to log a visit.',
              FloatingActionButton.extended(
                onPressed: _addVisit,
                icon: const Icon(Icons.add),
                label: const Text('Log a visit'),
              ),
              above: true,
            ),
    );
  }
}
