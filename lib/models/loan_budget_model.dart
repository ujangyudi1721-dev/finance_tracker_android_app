
class LoanBudgetModel {
  final String id;
  final String householdId;
  final String loanId;
  final String loanName;
  final String? relatedParty;
  final String loanStatus;
  final DateTime period;
  final double budgetAmount;
  final bool isManualOverride;
  final DateTime? updatedAt;

  const LoanBudgetModel({
    required this.id,
    required this.householdId,
    required this.loanId,
    required this.loanName,
    this.relatedParty,
    required this.loanStatus,
    required this.period,
    required this.budgetAmount,
    required this.isManualOverride,
    this.updatedAt,
  });

  // Sisa anggaran cicilan.
  double get remainingAmount => budgetAmount;

  // Status pinjaman.
  bool get isActive => loanStatus == 'active';

  bool get isCompleted => loanStatus == 'completed';

  bool get isCancelled => loanStatus == 'cancelled';

  // Mengubah data Supabase menjadi Model.
  factory LoanBudgetModel.fromMap(Map<String, dynamic> map) {
    final loanData = map['loans'];

    final Map<String, dynamic> loan;

    if (loanData is Map<String, dynamic>) {
      loan = loanData;
    } else if (loanData is List && loanData.isNotEmpty) {
      loan = Map<String, dynamic>.from(loanData.first);
    } else {
      loan = {};
    }

    return LoanBudgetModel(
      id: map['id'].toString(),
      householdId: map['household_id'].toString(),
      loanId: map['loan_id'].toString(),
      loanName: loan['nama']?.toString() ?? 'Pinjaman',
      relatedParty: loan['pihak_terkait']?.toString(),
      loanStatus: loan['status']?.toString() ?? 'unknown',
      period: DateTime.parse(map['periode'].toString()),
      budgetAmount: (map['jumlah_anggaran'] as num).toDouble(),
      isManualOverride: map['is_manual_override'] == true,
      updatedAt: map['updated_at'] == null
          ? null
          : DateTime.tryParse(map['updated_at'].toString()),
    );
  }
}
