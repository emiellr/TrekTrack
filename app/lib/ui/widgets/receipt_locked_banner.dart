import 'package:material_ui/material_ui.dart';

import '../../domain/receipt.dart';

/// Banner explaining that a reimbursed receipt is locked for non-admin members.
class ReceiptLockedBanner extends StatelessWidget {
  const ReceiptLockedBanner({super.key = const Key('receipt-locked-banner')});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                receiptLockedMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
