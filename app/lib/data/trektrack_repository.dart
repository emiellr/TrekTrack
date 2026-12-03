import '../domain/member.dart';

class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => 'AuthException: $message';
}

/// Single seam encapsulating all TrekTrack backend operations.
abstract class TrekTrackRepository {
  Member? get currentMember;

  Future<Member?> restoreSession();

  Future<Member> signIn({
    required String email,
    required String password,
  });

  Future<void> signOut();

  Future<List<Member>> listActiveMembers();
}
