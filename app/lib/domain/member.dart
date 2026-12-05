enum MemberRole {
  member,
  admin;

  static MemberRole fromApi(String value) {
    return value == 'admin' ? MemberRole.admin : MemberRole.member;
  }

  String toApi() => name;
}

String formatMemberDisplayName(String name, {required bool archived}) {
  return archived ? '$name (gearchiveerd)' : name;
}

class Member {
  const Member({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.archived = false,
    this.balanceCents = 0,
  });

  final String id;
  final String name;
  final String email;
  final MemberRole role;
  final bool archived;
  final int balanceCents;

  bool get isAdmin => role == MemberRole.admin;

  String get displayName =>
      formatMemberDisplayName(name, archived: archived);

  Member copyWith({
    String? id,
    String? name,
    String? email,
    MemberRole? role,
    bool? archived,
    int? balanceCents,
  }) {
    return Member(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      archived: archived ?? this.archived,
      balanceCents: balanceCents ?? this.balanceCents,
    );
  }
}

class CreateMemberInput {
  const CreateMemberInput({
    required this.name,
    required this.email,
    required this.password,
    this.role = MemberRole.member,
  });

  final String name;
  final String email;
  final String password;
  final MemberRole role;
}

class MemberException implements Exception {
  const MemberException(this.message);

  final String message;

  @override
  String toString() => 'MemberException: $message';
}
