import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/member.dart';
import '../../state/providers.dart';
import '../widgets/settlements_list_section.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settlementsAsync = ref.watch(settlementsProvider);
    final membersAsync = ref.watch(allMembersProvider);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(settlementsProvider);
        ref.invalidate(allMembersProvider);
        await Future.wait([
          ref.read(settlementsProvider.future),
          ref.read(allMembersProvider.future),
        ]);
      },
      child: settlementsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Kan geschiedenis niet laden.',
              style: theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () {
                ref.invalidate(settlementsProvider);
                ref.invalidate(allMembersProvider);
              },
              child: const Text('Opnieuw proberen'),
            ),
          ],
        ),
        data: (settlements) {
          final members = membersAsync.valueOrNull ?? const <Member>[];
          final membersById = {for (final m in members) m.id: m};

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Verrekeningen',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      SettlementsListSection(
                        settlements: settlements,
                        membersById: membersById,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
