class MemberLunchStatistic {
  const MemberLunchStatistic({
    required this.memberId,
    required this.memberName,
    required this.archived,
    required this.timesPaid,
    required this.totalLunchPaidCents,
    required this.lunchParticipations,
    required this.totalLunchShareCents,
    required this.avgLunchCostCents,
  });

  final String memberId;
  final String memberName;
  final bool archived;
  final int timesPaid;
  final int totalLunchPaidCents;
  final int lunchParticipations;
  final int totalLunchShareCents;
  final int avgLunchCostCents;
}

class LunchStatistics {
  const LunchStatistics({
    required this.totalLunchRuns,
    required this.totalLunchCents,
    required this.totalParticipations,
    required this.avgCostPerParticipantCents,
    required this.memberStats,
  });

  const LunchStatistics.empty()
      : totalLunchRuns = 0,
        totalLunchCents = 0,
        totalParticipations = 0,
        avgCostPerParticipantCents = 0,
        memberStats = const [];

  final int totalLunchRuns;
  final int totalLunchCents;
  final int totalParticipations;
  final int avgCostPerParticipantCents;
  final List<MemberLunchStatistic> memberStats;

  bool get hasLunchData => totalParticipations > 0;

  List<MemberLunchStatistic> get activeMemberStats =>
      memberStats.where((m) => !m.archived).toList(growable: false);
}
