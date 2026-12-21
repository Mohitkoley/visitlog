import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/visits_controller.dart';
import '../domain/visit.dart';
import 'widgets/visit_guide.dart';

class VisitFormPage extends ConsumerStatefulWidget {
  const VisitFormPage({super.key, this.visit, this.guide});
  final Visit? visit;
  final VisitGuide? guide;

  @override
  ConsumerState<VisitFormPage> createState() => _VisitFormPageState();
}

class _VisitFormPageState extends ConsumerState<VisitFormPage> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _note = TextEditingController();
  String? _outcome;
  bool _saving = false;
  bool _confirming = false;
  bool _selectedSuggestion = false;
  late final Future<List<String>> _shopNames;

  @override
  void initState() {
    super.initState();
    _shop.text = widget.visit?.shop ?? '';
    _note.text = widget.visit?.note ?? '';
    _outcome = widget.visit?.outcome;
    _selectedSuggestion = widget.visit != null;
    _shopNames = ref.read(visitRepositoryProvider).shopNames();
  }

  bool get _hasChanges =>
      _shop.text != (widget.visit?.shop ?? '') ||
      _note.text != (widget.visit?.note ?? '') ||
      _outcome != widget.visit?.outcome;

  Future<void> _leave() async {
    if (_saving || _confirming) return;
    if (!_hasChanges) {
      Navigator.pop(context);
      return;
    }
    _confirming = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this visit?'),
        content: const Text(
          kIsWeb
              ? 'Your changes have not been saved in this browser.'
              : 'Your changes have not been saved on this phone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    _confirming = false;
    if (discard == true && mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _shop.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate() || _saving) return;
    if (widget.visit != null && !_hasChanges) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(visitsProvider.notifier)
          .save(_shop.text, _outcome!, _note.text, existing: widget.visit);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              kIsWeb
                  ? 'Could not save in this browser. Please try again.'
                  : 'Could not save on this phone. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _step(
    GlobalKey? key,
    String description,
    Widget child, {
    bool above = false,
  }) => key == null
      ? child
      : widget.guide!.step(key, description, child, above: above);

  @override
  Widget build(BuildContext context) {
    ref.watch(visitsProvider);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_saving && !_hasChanges,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Back',
            onPressed: _saving ? null : _leave,
            icon: const BackButtonIcon(),
          ),
          title: Text(widget.visit == null ? 'Log a visit' : 'Edit visit'),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _form,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        widget.visit == null
                            ? 'Add shop details'
                            : 'Edit shop details',
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        kIsWeb
                            ? 'Saved in this browser, even without a signal.'
                            : 'Saved on your phone, even without a signal.',
                        style: text.bodyLarge?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 28),
                      _step(
                        widget.guide?.shop,
                        'Enter the shop name.',
                        TextFormField(
                          controller: _shop,
                          enabled: !_saving,
                          onChanged: (_) =>
                              setState(() => _selectedSuggestion = false),
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Shop name',
                            hintText: 'e.g. Gupta General Store',
                            border: OutlineInputBorder(),
                          ),
                          validator: (value) =>
                              value == null || value.trim().isEmpty
                              ? 'Enter the shop name'
                              : null,
                        ),
                      ),
                      FutureBuilder<List<String>>(
                        future: _shopNames,
                        builder: (context, snapshot) {
                          final query = _shop.text.trim().toLowerCase();
                          if (_saving ||
                              _selectedSuggestion ||
                              query.isEmpty ||
                              !snapshot.hasData) {
                            return const SizedBox.shrink();
                          }
                          final seen = <String>{};
                          final suggestions = snapshot.data!
                              .where((name) {
                                final normalized = name.trim().toLowerCase();
                                return normalized.contains(query) &&
                                    seen.add(normalized);
                              })
                              .take(5)
                              .toList();
                          if (suggestions.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const SizedBox(height: 8),
                              Text(
                                'Previously visited shops',
                                style: text.labelLarge,
                              ),
                              ...suggestions.map(
                                (name) => ListTile(
                                  dense: true,
                                  leading: const Icon(
                                    Icons.storefront_outlined,
                                  ),
                                  title: Text(name),
                                  onTap: () => setState(() {
                                    _shop.value = TextEditingValue(
                                      text: name,
                                      selection: TextSelection.collapsed(
                                        offset: name.length,
                                      ),
                                    );
                                    _selectedSuggestion = true;
                                  }),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      _step(
                        widget.guide?.outcome,
                        'Choose the visit outcome.',
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          itemHeight: null,
                          initialValue: _outcome,
                          decoration: const InputDecoration(
                            labelText: 'Visit outcome',
                            border: OutlineInputBorder(),
                          ),
                          hint: const Text('Select an outcome'),
                          items: const [
                            DropdownMenuItem(
                              value: 'Visited',
                              child: Text('Visited'),
                            ),
                            DropdownMenuItem(
                              value: 'Follow-up needed',
                              child: Text('Follow-up needed'),
                            ),
                            DropdownMenuItem(
                              value: 'Shop closed',
                              child: Text('Shop closed'),
                            ),
                          ],
                          onChanged: _saving
                              ? null
                              : (value) => setState(() => _outcome = value),
                          validator: (value) =>
                              value == null ? 'Select a visit outcome' : null,
                        ),
                      ),
                      const SizedBox(height: 24),
                      _step(
                        widget.guide?.note,
                        'Add an optional note.',
                        TextFormField(
                          controller: _note,
                          enabled: !_saving,
                          onChanged: (_) => setState(() {}),
                          minLines: 3,
                          maxLines: 5,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            labelText: 'Note (optional)',
                            hintText: 'Anything to remember for next time',
                            alignLabelWithHint: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 32),
                      _step(
                        widget.guide?.save,
                        kIsWeb
                            ? 'Save in this browser, even offline.'
                            : 'Save on this phone, even offline.',
                        ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 56),
                          child: FilledButton.icon(
                            onPressed: _saving ? null : _save,
                            icon: const Icon(Icons.check),
                            label: Text(
                              _saving
                                  ? 'Saving…'
                                  : widget.visit == null
                                  ? 'Save visit'
                                  : 'Save changes',
                            ),
                          ),
                        ),
                        above: true,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
