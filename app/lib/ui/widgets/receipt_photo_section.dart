import 'package:material_ui/material_ui.dart';

import '../../domain/receipt.dart';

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
    final displayName =
        selectedPhoto?.filename ?? existingPhotoName;

    return Card.outlined(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.receipt_long_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Foto van het bonnetje (optioneel)',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!_hasPhoto) ...[
              Text(
                'Handig als bewijs voor de maandelijkse fruitdeclaratie en transparantie.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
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
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: selectedPhoto != null
                      ? Image.memory(
                          selectedPhoto!.bytes,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => _brokenPreview(theme),
                        )
                      : Image.network(
                          existingPhotoUrl,
                          fit: BoxFit.contain,
                          errorBuilder: (_, _, _) => _brokenPreview(theme),
                        ),
                ),
              ),
              if (displayName.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  displayName,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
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

  Widget _brokenPreview(ThemeData theme) {
    return Container(
      height: 120,
      color: theme.colorScheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: theme.colorScheme.onSurfaceVariant,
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
    return Card(
      key: const Key('fruit-photo-reminder'),
      margin: EdgeInsets.zero,
      color: theme.colorScheme.tertiaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.lightbulb_outline,
              color: theme.colorScheme.onTertiaryContainer,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tip: voeg een foto van het bonnetje toe voor de fruitdeclaratie.',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Geen foto bij de hand? Je kunt het bonnetje gewoon zonder foto opslaan.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onTertiaryContainer,
                    ),
                  ),
                  const SizedBox(height: 8),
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
