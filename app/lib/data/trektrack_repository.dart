import '../domain/fruit_reimbursement.dart';
import '../domain/lunch_statistics.dart';
import '../domain/member.dart';
import '../domain/month_key.dart';
import '../domain/receipt.dart';
import '../domain/settlement.dart';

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

  Future<Member> createMember(CreateMemberInput input);

  Future<Member> updateMember(
    String memberId, {
    MemberRole? role,
    bool? archived,
    String? name,
  });

  Future<Receipt> createReceipt(CreateReceiptInput input);

  Future<List<Receipt>> listReceipts({
    MonthKey? month,
    String? payerId,
  });

  Future<Receipt?> getReceipt(String id);

  Future<Receipt> updateReceipt(String id, UpdateReceiptInput input);

  Future<void> deleteReceipt(String id);

  Future<Receipt> uploadReceiptPhoto(String receiptId, ReceiptPhoto photo);

  Future<Receipt> deleteReceiptPhoto(String receiptId);

  Future<List<Settlement>> listSettlements();

  Future<Settlement> createSettlement(CreateSettlementInput input);

  Future<void> deleteSettlement(String settlementId);

  Future<List<MonthlyFruitSummary>> listMonthlyFruitSummaries(MonthKey month);

  Future<MarkFruitReimbursementsResult> markFruitReimbursements({
    required ReceiptFruitStatus status,
    List<String>? receiptIds,
    String? memberId,
    MonthKey? month,
  });

  Future<LunchStatistics> getLunchStatistics();

  /// Emits an event whenever backend changes affect member Lunch Balances
  /// or membership (Receipts, Settlements, or Members).
  Stream<void> watchBalanceChanges();
}
