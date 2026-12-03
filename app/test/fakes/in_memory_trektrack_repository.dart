import 'package:trektrack/data/trektrack_repository.dart';
import 'package:trektrack/domain/member.dart';

class InMemoryTrekTrackRepository implements TrekTrackRepository {
  InMemoryTrekTrackRepository({
    List<Member> members = const [],
    Map<String, String> passwordsByEmail = const {},
    Member? initialSession,
  })  : _members = List<Member>.from(members),
        _passwordsByEmail = Map<String, String>.from(passwordsByEmail),
        _currentMember = initialSession;

  final List<Member> _members;
  final Map<String, String> _passwordsByEmail;
  Member? _currentMember;

  @override
  Member? get currentMember => _currentMember;

  @override
  Future<Member?> restoreSession() async {
    return _currentMember;
  }

  @override
  Future<Member> signIn({
    required String email,
    required String password,
  }) async {
    final normalized = email.trim().toLowerCase();
    final expectedPassword = _passwordsByEmail[normalized];
    if (expectedPassword == null || expectedPassword != password) {
      throw const AuthException('Onjuist e-mailadres of wachtwoord.');
    }

    final member = _members.firstWhere(
      (m) => m.email.toLowerCase() == normalized,
      orElse: () => throw const AuthException('Onjuist e-mailadres of wachtwoord.'),
    );
    _currentMember = member;
    return member;
  }

  @override
  Future<void> signOut() async {
    _currentMember = null;
  }

  @override
  Future<List<Member>> listActiveMembers() async {
    if (_currentMember == null) {
      throw const AuthException('Niet ingelogd.');
    }
    final active = _members.where((m) => !m.archived).toList()
      ..sort((a, b) {
        final cmp = a.balanceCents.compareTo(b.balanceCents);
        return cmp != 0 ? cmp : a.name.compareTo(b.name);
      });
    return active;
  }
}
