import 'package:material_ui/material_ui.dart';

import '../../domain/receipt.dart';
import '../../theme/app_theme.dart';

/// Reusable form section for attaching, previewing, replacing, and removing
/// an optional receipt photo.
class ReceiptPhotoSection extends StatelessWidget {
  const ReceiptPhotoSection({
    super.key,
    required this.selectedPhoto,
    this.existingPhotoName = '',
    this.existingPhotoUrl = '',
    required this.enabled,
    required this.onPickPhoto,
    required this.onRemovePhoto,
  });

  final ReceiptPhoto? selectedPhoto;
  final String existingPhotoName;
  final String existingPhotoUrl;
  final bool enabled;
  final Future<void> Function({bool preferCamera}) onPickPhoto;
  final VoidCallback onRemovePhoto;

  bool get _hasPhoto =>
      selectedPhoto != null || existingPhotoUrl.isNotEmpty || existingPhotoName.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final displayName =
        selectedPhoto?.filename ?? existingPhotoName;

    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: palette.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  size: 20,
                  color: palette.ink,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Foto van het bonnetje (optioneel)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!_hasPhoto) ...[
              Text(
                'Handig als bewijs voor de maandelijkse fruitvergoeding en transparantie.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: palette.inkMuted,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('receipt-photo-pick'),
                    onPressed: enabled ? () => onPickPhoto(preferCamera: false) : null,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Foto kiezen'),
                  ),
                  OutlinedButton.icon(
                    key: const Key('receipt-photo-camera'),
                    onPressed: enabled ? () => onPickPhoto(preferCamera: true) : null,
                    icon: const Icon(Icons.photo_camera_outlined),
                    label: const Text('Camera'),
                  ),
                ],
              ),
            ] else ...[
              ClipRRect(
                key: const Key('receipt-photo-preview'),
                borderRadius: BorderRadius.circular(10),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: selectedPhoto != null
                      ? Image.memory(
                          selectedPhoto!.bytes,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => _brokenPreview(palette),
                        )
                      : Image.network(
                          existingPhotoUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => _brokenPreview(palette),
                        ),
                ),
              ),
              if (displayName.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  displayName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: palette.inkMuted,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    key: const Key('receipt-photo-replace'),
                    onPressed: enabled ? () => onPickPhoto(preferCamera: false) : null,
                    icon: const Icon(Icons.swap_horiz),
                    label: const Text('Vervangen'),
                  ),
                  TextButton.icon(
                    key: const Key('receipt-photo-remove'),
                    onPressed: enabled ? onRemovePhoto : null,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Verwijderen'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _brokenPreview(EditorialPalette palette) {
    return Container(
      height: 120,
      color: palette.surfaceSubtle,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: palette.inkMuted,
      ),
    );
  }
}

/// Non-blocking friendly Dutch reminder displayed when Fruit Total > €0 and no
/// receipt photo is attached.
class FruitPhotoReminderBanner extends StatelessWidget {
  const FruitPhotoReminderBanner({
    super.key,
    required this.enabled,
    required this.onAddPhoto,
  });

  final bool enabled;
  final VoidCallback onAddPhoto;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    return Card(
      key: const Key('fruit-photo-reminder'),
      elevation: 0,
      margin: EdgeInsets.zero,
      color: palette.amber.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        side: BorderSide(color: palette.amber.mid, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lightbulb_outline,
              color: palette.amber.ink,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tip: voeg een foto van het bonnetje toe voor de fruitvergoeding.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.amber.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Geen foto bij de hand? Je kunt het bonnetje gewoon zonder foto opslaan.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: palette.ink,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('reminder-add-photo-button'),
                    onPressed: enabled ? onAddPhoto : null,
                    icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                    label: const Text('Foto toevoegen'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
