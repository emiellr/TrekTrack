import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../state/providers.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final membersAsync = ref.watch(activeMembersProvider);
    final theme = Theme.of(context);

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('new-receipt-button'),
        onPressed: () => context.push('/bonnetje/nieuw'),
        icon: const Icon(Icons.add),
        label: const Text('Nieuw bonnetje'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(activeMembersProvider);
          await ref.read(activeMembersProvider.future);
        },
        child: membersAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Text(
                'Kan leden niet laden.',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.tonal(
                onPressed: () => ref.invalidate(activeMembersProvider),
                child: const Text('Opnieuw proberen'),
              ),
            ],
          ),
          data: (members) {
            if (members.isEmpty) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: const [
                  Center(child: Text('Geen actieve leden gevonden.')),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
              itemCount: members.length + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      'Lunchbalans',
                      style: theme.textTheme.titleLarge,
                    ),
                  );
                }
                final member = members[index - 1];
                final balanceColor = member.balanceCents < 0
                    ? theme.colorScheme.error
                    : member.balanceCents > 0
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface;

                return Card(
                  key: Key('member-tile-${member.id}'),
                  child: ListTile(
                    leading: CircleAvatar(
                      child: Text(
                        member.name.isNotEmpty
                            ? member.name.characters.first.toUpperCase()
                            : '?',
                      ),
                    ),
                    title: Text(member.name),
                    trailing: Text(
                      formatEuro(member.balanceCents),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: balanceColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
