import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../application/visits_controller.dart';

class VisitFormPage extends ConsumerStatefulWidget {
  const VisitFormPage({super.key});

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

  bool get _hasChanges =>
      _shop.text.isNotEmpty || _note.text.isNotEmpty || _outcome != null;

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
        content: const Text('Your changes have not been saved on this phone.'),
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
    setState(() => _saving = true);
    try {
      await ref
          .read(visitsProvider.notifier)
          .save(_shop.text, _outcome!, _note.text);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save on this phone. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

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
          title: const Text('Log a visit'),
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                  children: [
                    Text(
                      'Add shop details',
                      style: text.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Saved on your phone, even without a signal.',
                      style: text.bodyLarge?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 28),
                    TextFormField(
                      controller: _shop,
                      enabled: !_saving,
                      onChanged: (_) => setState(() {}),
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
                    const SizedBox(height: 24),
                    DropdownButtonFormField<String>(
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
                    const SizedBox(height: 24),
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
                    const SizedBox(height: 32),
                    SizedBox(
                      height: 56,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.check),
                        label: Text(_saving ? 'Saving…' : 'Save visit'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
