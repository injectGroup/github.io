import 'package:flutter/material.dart';
import 'package:gudgide/core/constants.dart';

class LegalFooter extends StatelessWidget {
  const LegalFooter({super.key});

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(
          height: 1.3,
          color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.7),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(GudGuideLegal.tradingLine, style: style),
          const SizedBox(height: 4),
          Text(GudGuideLegal.address, style: style),
        ],
      ),
    );
  }
}
