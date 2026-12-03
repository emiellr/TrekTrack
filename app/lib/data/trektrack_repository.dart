import '../domain/member.dart';
import '../domain/receipt.dart';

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

  Future<List<Member>> listAllMembers();

  Future<Receipt> createReceipt(CreateReceiptInput input);

  Future<List<Receipt>> listReceipts({
    String? month,
    String? payerId,
  });

  Future<Receipt?> getReceipt(String id);

  Future<Receipt> updateReceipt(String id, UpdateReceiptInput input);

  Future<void> deleteReceipt(String id);

  Future<Receipt> uploadReceiptPhoto(String receiptId, ReceiptPhoto photo);

  Future<Receipt> deleteReceiptPhoto(String receiptId);

  /// Emits an event whenever backend changes affect member Lunch Balances
  /// (e.g. a Receipt is created, updated, or deleted).
  Stream<void> watchBalanceChanges();
}
