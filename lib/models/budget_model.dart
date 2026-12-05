
class BudgetModel {
  final String id;
  final String householdId;
  final String categoryId;
  final String category;
  final DateTime period;
  final double budgetAmount;

  // Realisasi pengeluaran dihitung dari transaksi.
  final double actualAmount;

  const BudgetModel({
    required this.id,
    required this.householdId,
    required this.categoryId,
    required this.category,
    required this.period,
    required this.budgetAmount,
    this.actualAmount = 0,
  });

  // Sisa anggaran.
  double get remainingAmount => budgetAmount - actualAmount;

  // Persentase penggunaan anggaran.
  double get usagePercentage {
    if (budgetAmount <= 0) return 0;
    return (actualAmount / budgetAmount) * 100;
  }

  // Apakah anggaran sudah terlampaui?
  bool get isOverBudget => actualAmount > budgetAmount;

  // Apakah anggaran sudah mencapai batas?
  bool get isAtLimit => actualAmount >= budgetAmount;

  factory BudgetModel.fromMap(Map<String, dynamic> map) {
    final categoryRelation = map['transaction_categories'];

    String categoryName = '';

    if (categoryRelation is Map) {
      categoryName =
          (categoryRelation['nama'] as String? ?? '').trim();
    }

    return BudgetModel(
      id: map['id']?.toString() ?? '',
      householdId: map['household_id']?.toString() ?? '',
      categoryId: map['category_id']?.toString() ?? '',
      category: categoryName,
      period: DateTime.tryParse('${map['periode']}') ??
          DateTime.now(),
      budgetAmount:
          (map['jumlah_anggaran'] as num?)?.toDouble() ?? 0,
      actualAmount:
          (map['actual_amount'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'household_id': householdId,
        'category_id': categoryId,
        'category_tipe': 'expense',
        'periode':
            '${period.year.toString().padLeft(4, '0')}-'
            '${period.month.toString().padLeft(2, '0')}-01',
        'jumlah_anggaran': budgetAmount,
      };
}
