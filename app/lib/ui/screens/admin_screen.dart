import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/currency.dart';
import '../../domain/member.dart';
import '../../domain/settlement.dart';
import '../../state/providers.dart';
import '../../theme/app_theme.dart';
import '../widgets/settlements_list_section.dart';

class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  final Set<String> _busyMemberIds = {};

  Future<void> _openCreateMemberDialog() async {
    final created = await showDialog<bool>(
      context: context,
      builder: (context) => const _CreateMemberDialog(),
    );
    if (created == true && mounted) {
      ref.invalidate(allMembersProvider);
      ref.invalidate(activeMembersProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Lid toegevoegd.')),
      );
    }
  }

  Future<void> _toggleRole(Member member) async {
    if (_busyMemberIds.contains(member.id)) return;
    setState(() => _busyMemberIds.add(member.id));
    final nextRole =
        member.isAdmin ? MemberRole.member : MemberRole.admin;
    try {
      await ref.read(trekTrackRepositoryProvider).updateMember(
            member.id,
            role: nextRole,
          );
      ref.invalidate(allMembersProvider);
      ref.invalidate(activeMembersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextRole == MemberRole.admin
                ? '${member.name} is nu beheerder.'
                : '${member.name} is nu lid.',
          ),
        ),
      );
    } on MemberException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _busyMemberIds.remove(member.id));
      }
    }
  }

  Future<void> _toggleArchive(Member member) async {
    if (_busyMemberIds.contains(member.id)) return;
    setState(() => _busyMemberIds.add(member.id));
    final nextArchived = !member.archived;
    try {
      await ref.read(trekTrackRepositoryProvider).updateMember(
            member.id,
            archived: nextArchived,
          );
      ref.invalidate(allMembersProvider);
      ref.invalidate(activeMembersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            nextArchived
                ? '${member.name} is gearchiveerd.'
                : '${member.name} is hersteld.',
          ),
        ),
      );
    } on MemberException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _busyMemberIds.remove(member.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final auth = ref.watch(authStateProvider);
    final currentMemberId = auth.member?.id;

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: palette.surface,
            elevation: 0,
            child: TabBar(
              labelColor: palette.ink,
              unselectedLabelColor: palette.inkMuted,
              indicatorColor: palette.ink,
              indicatorWeight: 2.5,
              dividerColor: palette.border,
              dividerHeight: 1,
              splashFactory: NoSplash.splashFactory,
              overlayColor: WidgetStatePropertyAll<Color>(
                palette.ink.withValues(alpha: 0.05),
              ),
              labelStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              unselectedLabelStyle: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w500,
              ),
              tabs: const [
                Tab(
                  key: Key('admin-tab-members'),
                  icon: Icon(Icons.group_outlined),
                  text: 'Leden',
                ),
                Tab(
                  key: Key('admin-tab-settlements'),
                  icon: Icon(Icons.swap_horiz),
                  text: 'Verrekeningen',
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _buildMembersTab(context, currentMemberId),
                const _SettlementsAdminTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMembersTab(BuildContext context, String? currentMemberId) {
    final membersAsync = ref.watch(allMembersProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(allMembersProvider);
        await ref.read(allMembersProvider.future);
      },
      child: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Kan leden niet laden.',
              style: theme.textTheme.titleMedium?.copyWith(
                color: palette.negative.ink,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => ref.invalidate(allMembersProvider),
              child: const Text('Opnieuw proberen'),
            ),
          ],
        ),
        data: (members) {
          final activeMembers = members.where((m) => !m.archived).toList();
          final archivedMembers = members.where((m) => m.archived).toList();

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Actieve leden (${activeMembers.length})',
                            style: theme.textTheme.titleLarge,
                          ),
                          FilledButton.icon(
                            key: const Key('admin-add-member-button'),
                            onPressed: _openCreateMemberDialog,
                            icon: const Icon(Icons.person_add_outlined),
                            label: const Text('Lid toevoegen'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (activeMembers.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 16),
                          child: Text('Geen actieve leden gevonden.'),
                        )
                      else
                        for (final member in activeMembers) ...[
                          _MemberManagementCard(
                            member: member,
                            isCurrentUser: member.id == currentMemberId,
                            isBusy: _busyMemberIds.contains(member.id),
                            onToggleRole: () => _toggleRole(member),
                            onToggleArchive: () => _toggleArchive(member),
                          ),
                          const SizedBox(height: 8),
                        ],
                      if (archivedMembers.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          'Gearchiveerde leden (${archivedMembers.length})',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: palette.inkMuted,
                          ),
                        ),
                        const SizedBox(height: 8),
                        for (final member in archivedMembers) ...[
                          _MemberManagementCard(
                            member: member,
                            isCurrentUser: member.id == currentMemberId,
                            isBusy: _busyMemberIds.contains(member.id),
                            onToggleRole: () => _toggleRole(member),
                            onToggleArchive: () => _toggleArchive(member),
                          ),
                          const SizedBox(height: 8),
                        ],
                      ],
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

class _MemberManagementCard extends StatelessWidget {
  const _MemberManagementCard({
    required this.member,
    required this.isCurrentUser,
    required this.isBusy,
    required this.onToggleRole,
    required this.onToggleArchive,
  });

  final Member member;
  final bool isCurrentUser;
  final bool isBusy;
  final VoidCallback onToggleRole;
  final VoidCallback onToggleArchive;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;
    final balanceColor = member.balanceCents < 0
        ? palette.negative.ink
        : member.balanceCents > 0
            ? palette.positive.ink
            : palette.ink;
    final avatarBg = member.archived
        ? palette.surfaceSubtle
        : member.isAdmin
            ? palette.lavender.surface
            : palette.warmCream;
    final avatarBorder = member.archived
        ? palette.border
        : member.isAdmin
            ? palette.lavender.mid
            : palette.borderWarm;
    final avatarFg = member.archived
        ? palette.inkMuted
        : member.isAdmin
            ? palette.lavender.ink
            : palette.ink;

    return Card(
      key: Key('admin-member-tile-${member.id}'),
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: avatarBg,
                    border: Border.all(color: avatarBorder, width: 1),
                  ),
                  child: Text(
                    member.name.isNotEmpty
                        ? member.name.characters.first.toUpperCase()
                        : '?',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: avatarFg,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            member.name,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: palette.ink,
                            ),
                          ),
                          if (isCurrentUser)
                            Text(
                              '(jij)',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: palette.inkMuted,
                              ),
                            ),
                          _EditorialBadgePill(
                            label: member.isAdmin ? 'Beheerder' : 'Lid',
                            backgroundColor: member.isAdmin
                                ? palette.lavender.surface
                                : palette.surfaceSubtle,
                            borderColor: member.isAdmin
                                ? palette.lavender.mid
                                : palette.border,
                            foregroundColor: member.isAdmin
                                ? palette.lavender.ink
                                : palette.inkMuted,
                          ),
                          if (member.archived)
                            _EditorialBadgePill(
                              label: 'Gearchiveerd',
                              backgroundColor: palette.amber.surface,
                              borderColor: palette.amber.mid,
                              foregroundColor: palette.amber.ink,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        member.email,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  formatEuro(member.balanceCents),
                  style: AppTypography.tabularCurrency(
                    theme.textTheme.titleMedium?.copyWith(
                      color: balanceColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: Key('admin-toggle-role-${member.id}'),
                  onPressed: isBusy || isCurrentUser ? null : onToggleRole,
                  icon: Icon(
                    member.isAdmin
                        ? Icons.person_outline
                        : Icons.admin_panel_settings_outlined,
                    size: 18,
                  ),
                  label: Text(
                    member.isAdmin ? 'Maak lid' : 'Maak beheerder',
                  ),
                ),
                OutlinedButton.icon(
                  key: Key('admin-toggle-archive-${member.id}'),
                  onPressed: isBusy || isCurrentUser ? null : onToggleArchive,
                  icon: Icon(
                    member.archived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined,
                    size: 18,
                  ),
                  label: Text(member.archived ? 'Herstel' : 'Archiveer'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _EditorialBadgePill extends StatelessWidget {
  const _EditorialBadgePill({
    required this.label,
    required this.backgroundColor,
    required this.borderColor,
    required this.foregroundColor,
  });

  final String label;
  final Color backgroundColor;
  final Color borderColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: foregroundColor,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _CreateMemberDialog extends ConsumerStatefulWidget {
  const _CreateMemberDialog();

  @override
  ConsumerState<_CreateMemberDialog> createState() =>
      _CreateMemberDialogState();
}

class _CreateMemberDialogState extends ConsumerState<_CreateMemberDialog> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  MemberRole _role = MemberRole.member;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (name.isEmpty) {
      setState(() => _error = 'Vul een naam in.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Vul een geldig e-mailadres in.');
      return;
    }
    if (password.length < 8) {
      setState(
        () => _error = 'Wachtwoord moet minimaal 8 tekens bevatten.',
      );
      return;
    }

    setState(() {
      _error = null;
      _isSubmitting = true;
    });

    try {
      await ref.read(trekTrackRepositoryProvider).createMember(
            CreateMemberInput(
              name: name,
              email: email,
              password: password,
              role: _role,
            ),
          );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on MemberException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Aanmaken van lid is mislukt.';
        _isSubmitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return AlertDialog(
      elevation: 0,
      backgroundColor: palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppTheme.dialogRadius),
        side: BorderSide(color: palette.border, width: 1),
      ),
      title: const Text('Nieuw lid toevoegen'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: palette.negative.surface,
                    borderRadius: BorderRadius.circular(AppTheme.inputRadius),
                    border: Border.all(color: palette.negative.mid, width: 1),
                  ),
                  child: Text(
                    _error!,
                    key: const Key('admin-member-error'),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: palette.negative.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                key: const Key('admin-member-name-input'),
                controller: _nameController,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Naam',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('admin-member-email-input'),
                controller: _emailController,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mailadres',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('admin-member-password-input'),
                controller: _passwordController,
                enabled: !_isSubmitting,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Tijdelijk wachtwoord',
                  helperText: 'Minimaal 8 tekens',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<MemberRole>(
                key: const Key('admin-member-role-dropdown'),
                initialValue: _role,
                dropdownColor: palette.surface,
                decoration: const InputDecoration(
                  labelText: 'Rol',
                ),
                items: const [
                  DropdownMenuItem(
                    value: MemberRole.member,
                    child: Text('Lid'),
                  ),
                  DropdownMenuItem(
                    value: MemberRole.admin,
                    child: Text('Beheerder'),
                  ),
                ],
                onChanged: _isSubmitting
                    ? null
                    : (value) {
                        if (value != null) {
                          setState(() => _role = value);
                        }
                      },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Annuleren'),
        ),
        FilledButton(
          key: const Key('admin-member-submit'),
          onPressed: _isSubmitting ? null : _submit,
          child: const Text('Toevoegen'),
        ),
      ],
    );
  }
}

class _SettlementsAdminTab extends ConsumerStatefulWidget {
  const _SettlementsAdminTab();

  @override
  ConsumerState<_SettlementsAdminTab> createState() =>
      _SettlementsAdminTabState();
}

class _SettlementsAdminTabState extends ConsumerState<_SettlementsAdminTab> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  final Set<String> _busySettlementIds = {};

  DateTime _selectedDate = DateTime.now();
  String? _selectedMemberId;
  bool _isSubmitting = false;
  String? _error;

  static final DateFormat _nlDateFormat = DateFormat('dd-MM-yyyy');

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      locale: const Locale('nl', 'NL'),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit(List<Member> members) async {
    setState(() => _error = null);

    final memberId = _selectedMemberId ?? (members.isNotEmpty ? members.first.id : null);
    if (memberId == null || !members.any((m) => m.id == memberId)) {
      setState(() => _error = 'Kies een lid.');
      return;
    }

    final amountCents = parseSignedEuroToCents(_amountController.text);
    if (amountCents == null || amountCents == 0) {
      setState(
        () => _error =
            'Vul een geldig bedrag ongelijk aan € 0,00 in (bijv. +12,50 of -5,00).',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await ref.read(trekTrackRepositoryProvider).createSettlement(
            CreateSettlementInput(
              memberId: memberId,
              amountCents: amountCents,
              date: _selectedDate,
              note: _noteController.text.trim(),
            ),
          );
      ref.invalidate(settlementsProvider);
      ref.invalidate(allMembersProvider);
      ref.invalidate(activeMembersProvider);
      if (!mounted) return;
      _amountController.clear();
      _noteController.clear();
      setState(() => _isSubmitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verrekening opgeslagen.')),
      );
    } on SettlementException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _isSubmitting = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Opslaan van verrekening is mislukt.';
        _isSubmitting = false;
      });
    }
  }

  Future<void> _deleteSettlement(Settlement settlement) async {
    if (_busySettlementIds.contains(settlement.id)) return;
    setState(() => _busySettlementIds.add(settlement.id));
    try {
      await ref
          .read(trekTrackRepositoryProvider)
          .deleteSettlement(settlement.id);
      ref.invalidate(settlementsProvider);
      ref.invalidate(allMembersProvider);
      ref.invalidate(activeMembersProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verrekening verwijderd.')),
      );
    } on SettlementException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) {
        setState(() => _busySettlementIds.remove(settlement.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final membersAsync = ref.watch(allMembersProvider);
    final settlementsAsync = ref.watch(settlementsProvider);
    final theme = Theme.of(context);
    final palette = context.editorialPalette;

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(settlementsProvider);
        ref.invalidate(allMembersProvider);
        await Future.wait([
          ref.read(settlementsProvider.future),
          ref.read(allMembersProvider.future),
        ]);
      },
      child: membersAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Kan leden niet laden.',
              style: theme.textTheme.titleMedium?.copyWith(
                color: palette.negative.ink,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => ref.invalidate(allMembersProvider),
              child: const Text('Opnieuw proberen'),
            ),
          ],
        ),
        data: (members) {
          if (members.isNotEmpty &&
              (_selectedMemberId == null ||
                  !members.any((m) => m.id == _selectedMemberId))) {
            _selectedMemberId = members.first.id;
          }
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
                      Card(
                        elevation: 0,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Nieuwe verrekening',
                                style: theme.textTheme.titleLarge,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Gebruik een positief bedrag om het saldo te verhogen of een negatief bedrag om het saldo te verlagen.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: palette.inkMuted,
                                ),
                              ),
                              const SizedBox(height: 16),
                              if (_error != null) ...[
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: palette.negative.surface,
                                    borderRadius: BorderRadius.circular(
                                      AppTheme.inputRadius,
                                    ),
                                    border: Border.all(
                                      color: palette.negative.mid,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    _error!,
                                    key: const Key('settlement-error'),
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: palette.negative.ink,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                              ],
                              DropdownButtonFormField<String>(
                                key: const Key('settlement-member-dropdown'),
                                initialValue: _selectedMemberId,
                                dropdownColor: palette.surface,
                                decoration: const InputDecoration(
                                  labelText: 'Lid',
                                  prefixIcon: Icon(Icons.person_outline),
                                ),
                                items: [
                                  for (final member in members)
                                    DropdownMenuItem<String>(
                                      value: member.id,
                                      child: Text(member.displayName),
                                    ),
                                ],
                                onChanged: _isSubmitting
                                    ? null
                                    : (value) {
                                        setState(
                                          () => _selectedMemberId = value,
                                        );
                                      },
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('settlement-amount-input'),
                                controller: _amountController,
                                enabled: !_isSubmitting,
                                style: AppTypography.tabularCurrency(
                                  theme.textTheme.bodyLarge,
                                ),
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                  decimal: true,
                                  signed: true,
                                ),
                                inputFormatters: [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9.,+\-€ ]'),
                                  ),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Bedrag',
                                  hintText: '+12,50 of -5,00',
                                  prefixText: '€ ',
                                ),
                              ),
                              const SizedBox(height: 12),
                              InkWell(
                                key: const Key('settlement-date-field'),
                                onTap: _isSubmitting ? null : _pickDate,
                                borderRadius: BorderRadius.circular(
                                  AppTheme.inputRadius,
                                ),
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Datum',
                                    prefixIcon:
                                        Icon(Icons.calendar_today_outlined),
                                  ),
                                  child: Text(
                                    _nlDateFormat.format(_selectedDate),
                                    style: AppTypography.tabularCurrency(
                                      theme.textTheme.bodyLarge,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('settlement-note-input'),
                                controller: _noteController,
                                enabled: !_isSubmitting,
                                decoration: const InputDecoration(
                                  labelText: 'Reden / notitie',
                                  hintText:
                                      'Bijv. Beginsaldo of uitdiensttreding',
                                ),
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                key: const Key('settlement-submit'),
                                onPressed: _isSubmitting || members.isEmpty
                                    ? null
                                    : () => _submit(members),
                                icon: _isSubmitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.check),
                                label: const Text('Verrekening opslaan'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        'Vastgelegde verrekeningen',
                        style: theme.textTheme.titleLarge,
                      ),
                      const SizedBox(height: 8),
                      settlementsAsync.when(
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        error: (_, _) => Text(
                          'Kan verrekeningen niet laden.',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: palette.negative.ink,
                          ),
                        ),
                        data: (settlements) => SettlementsListSection(
                          settlements: settlements,
                          membersById: membersById,
                          busySettlementIds: _busySettlementIds,
                          onDelete: _deleteSettlement,
                        ),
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
