import 'package:pocketbase/pocketbase.dart';

import '../domain/member.dart';
import 'trektrack_repository.dart';

class PocketBaseTrekTrackRepository implements TrekTrackRepository {
  PocketBaseTrekTrackRepository(this._pb);

  final PocketBase _pb;

  PocketBase get client => _pb;

  @override
  Member? get currentMember {
    if (!_pb.authStore.isValid) return null;
    final record = _pb.authStore.record;
    if (record == null) return null;
    return _memberFromRecord(record);
  }

  @override
  Future<Member?> restoreSession() async {
    if (!_pb.authStore.isValid) {
      return null;
    }
    try {
      final auth = await _pb.collection('users').authRefresh();
      return _memberFromRecord(auth.record);
    } on ClientException catch (e) {
      if (e.statusCode == 401 || e.statusCode == 403) {
        _pb.authStore.clear();
        return null;
      }
      // Keep locally stored session when offline/transient network error occurs.
      return currentMember;
    }
  }

  @override
  Future<Member> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final auth = await _pb.collection('users').authWithPassword(
            email.trim(),
            password,
          );
      return _memberFromRecord(auth.record);
    } on ClientException catch (e) {
      if (e.statusCode == 400 || e.statusCode == 401 || e.statusCode == 403) {
        throw const AuthException('Onjuist e-mailadres of wachtwoord.');
      }
      throw const AuthException('Kan geen verbinding maken met de server.');
    }
  }

  @override
  Future<void> signOut() async {
    _pb.authStore.clear();
  }

  @override
  Future<List<Member>> listActiveMembers() async {
    final records = await _pb.collection('member_balances').getFullList(
          filter: 'archived = false',
          sort: 'balance_cents,name',
        );
    return records.map(_memberFromRecord).toList();
  }

  Member _memberFromRecord(RecordModel record) {
    return Member(
      id: record.id,
      name: record.getStringValue('name'),
      email: record.getStringValue('email'),
      role: MemberRole.fromApi(record.getStringValue('role')),
      archived: record.getBoolValue('archived'),
      balanceCents: record.getIntValue('balance_cents'),
    );
  }
}
