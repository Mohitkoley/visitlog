import 'package:flutter/material.dart';

import '../../domain/visit.dart';

/// Shows every visit outcome at once, so choosing one takes a single tap.
class OutcomeField extends StatelessWidget {
  const OutcomeField({
    super.key,
    required this.initialValue,
    required this.enabled,
    required this.onChanged,
  });

  final String? initialValue;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => FormField<String>(
    initialValue: initialValue,
    validator: (value) => value == null ? 'Select a visit outcome' : null,
    builder: (field) => InputDecorator(
      decoration: InputDecoration(
        labelText: 'Visit outcome',
        errorText: field.errorText,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
      ),
      child: RadioGroup<String>(
        groupValue: field.value,
        onChanged: (value) {
          field.didChange(value);
          onChanged(value);
        },
        child: Column(
          children: [
            for (final outcome in visitOutcomes)
              RadioListTile<String>(
                value: outcome,
                enabled: enabled,
                selected: field.value == outcome,
                title: Text(outcome),
                contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              ),
          ],
        ),
      ),
    ),
  );
}
