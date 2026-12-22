import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/visits_controller.dart';
import '../domain/visit.dart';
import 'widgets/outcome_field.dart';
import 'widgets/shop_suggestions.dart';
import 'widgets/visit_guide.dart';

const _here = kIsWeb ? 'in this browser' : 'on this phone';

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

  bool get _editing => widget.visit != null;

  @override
  void initState() {
    super.initState();
    _shop.text = widget.visit?.shop ?? '';
    _note.text = widget.visit?.note ?? '';
    _outcome = widget.visit?.outcome;
    _selectedSuggestion = _editing;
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
        title: Text(_editing ? 'Discard changes?' : 'Discard this visit?'),
        content: const Text('Your changes have not been saved $_here.'),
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
    if (_saving) return;
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      // Save is always on screen, but the field to fix may be scrolled away.
      Scrollable.ensureVisible(invalid.first.context, alignment: 0.1);
      return;
    }
    if (_editing && !_hasChanges) {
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
            content: Text('Could not save $_here. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _selectSuggestion(String name) {
    FocusScope.of(context).unfocus();
    setState(() {
      _shop.value = TextEditingValue(
        text: name,
        selection: TextSelection.collapsed(offset: name.length),
      );
      _selectedSuggestion = true;
    });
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
    // Keeps the auto-disposed controller alive while the form is open, so a save can finish.
    ref.watch(visitsProvider);
    final colors = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final media = MediaQuery.of(context);
    // On a very short screen, such as landscape with the keyboard open, a
    // pinned button would leave no room for the fields.
    final pinSave = media.size.height - media.viewInsets.bottom >= 300;
    final saveButton = _step(
      widget.guide?.save,
      'Save $_here, even offline.',
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check),
          label: Text(
            _saving
                ? 'Saving…'
                : _editing
                ? 'Save changes'
                : 'Save visit',
          ),
        ),
      ),
      above: true,
    );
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
          title: Text(_editing ? 'Edit visit' : 'Log a visit'),
        ),
        bottomNavigationBar: pinSave
            ? Padding(
                padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
                child: SafeArea(
                  top: false,
                  child: Align(
                    heightFactor: 1,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                        child: SizedBox(
                          width: double.infinity,
                          child: saveButton,
                        ),
                      ),
                    ),
                  ),
                ),
              )
            : null,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _form,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _editing ? 'Edit shop details' : 'Add shop details',
                        style: text.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Saved $_here, even without a signal.',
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
                        builder: (context, snapshot) =>
                            _saving || _selectedSuggestion || !snapshot.hasData
                            ? const SizedBox.shrink()
                            : ShopSuggestions(
                                names: snapshot.data!,
                                query: _shop.text,
                                onSelected: _selectSuggestion,
                              ),
                      ),
                      const SizedBox(height: 24),
                      _step(
                        widget.guide?.outcome,
                        'Choose the visit outcome.',
                        OutcomeField(
                          initialValue: _outcome,
                          enabled: !_saving,
                          onChanged: (value) =>
                              setState(() => _outcome = value),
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
                      if (!pinSave) ...[const SizedBox(height: 32), saveButton],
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
