import 'package:material_ui/material_ui.dart';

import '../../domain/receipt.dart';
import '../../theme/app_theme.dart';

/// Banner explaining that a reimbursed receipt is locked for non-admin members.
class ReceiptLockedBanner extends StatelessWidget {
  const ReceiptLockedBanner({super.key = const Key('receipt-locked-banner')});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return Card(
      elevation: 0,
      color: palette.lavender.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: palette.lavender.mid, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lock_outline,
              size: 20,
              color: palette.lavender.ink,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                receiptLockedMessage,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: palette.lavender.ink,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
