import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

class VisitsHeader extends StatelessWidget {
  const VisitsHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          kIsWeb ? Icons.web : Icons.phone_android_outlined,
          size: 20,
          color: colors.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            kIsWeb
                ? 'Saved in this browser. Demo sync does not send data to a server.'
                : 'Saved on this phone. Demo sync does not send data to a server.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colors.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}
