import 'member.dart';

/// Deterministic ordering for determining whose turn it is to pay:
/// lowest Lunch Balance first, then alphabetical by name (case-insensitive,
/// then exact case), then by member ID.
int compareMembersForPayerTurn(Member a, Member b) {
  final balanceCmp = a.balanceCents.compareTo(b.balanceCents);
  if (balanceCmp != 0) return balanceCmp;

  final nameLowerCmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
  if (nameLowerCmp != 0) return nameLowerCmp;

  final nameCmp = a.name.compareTo(b.name);
  if (nameCmp != 0) return nameCmp;

  return a.id.compareTo(b.id);
}

/// Returns the active selected [Member] who should pay next, or `null` when
/// no active members are selected.
Member? selectSuggestedPayer(
  Iterable<Member> activeMembers,
  Set<String> selectedMemberIds,
) {
  final selected = activeMembers
      .where(
        (member) => !member.archived && selectedMemberIds.contains(member.id),
      )
      .toList();
  if (selected.isEmpty) return null;
  selected.sort(compareMembersForPayerTurn);
  return selected.first;
}
