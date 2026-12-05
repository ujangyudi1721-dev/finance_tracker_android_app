
/// Data laporan pengeluaran per kategori.
class ReportCategoryModel {
  final String categoryId;
  final String categoryName;
  final double budgetAmount;
  final double actualAmount;

  const ReportCategoryModel({
    required this.categoryId,
    required this.categoryName,
    required this.budgetAmount,
    required this.actualAmount,
  });

  /// Sisa anggaran kategori.
  double get remainingAmount => budgetAmount - actualAmount;

  /// Persentase penggunaan anggaran.
  double get usagePercentage {
    if (budgetAmount <= 0) return 0;
    return (actualAmount / budgetAmount) * 100;
  }

  /// Apakah kategori sudah memiliki anggaran?
  bool get isBudgeted => budgetAmount > 0;

  /// Apakah pengeluaran melampaui anggaran?
  bool get isOverBudget => isBudgeted && actualAmount > budgetAmount;

  /// Apakah anggaran sudah mencapai batas?
  bool get isAtLimit => isBudgeted && actualAmount >= budgetAmount;
}

/// Data ringkasan pengeluaran bulanan untuk grafik.
class MonthlyTrendModel {
  final DateTime period;
  final double totalExpense;
  final double totalBudget;

  const MonthlyTrendModel({
    required this.period,
    required this.totalExpense,
    required this.totalBudget,
  });
}

/// Data lengkap laporan keuangan bulanan.
class MonthlyReportModel {
  final DateTime period;

  final double totalBudget;

  /// Total seluruh pengeluaran, termasuk kategori tanpa anggaran.
  final double totalActual;

  /// Pengeluaran yang hanya berasal dari kategori beranggaran.
  final double budgetedActual;

  /// Sisa anggaran setelah dikurangi realisasi kategori beranggaran.
  final double remainingBudget;

  final List<ReportCategoryModel> categories;
  final List<MonthlyTrendModel> monthlyTrend;

  const MonthlyReportModel({
    required this.period,
    required this.totalBudget,
    required this.totalActual,
    required this.budgetedActual,
    required this.remainingBudget,
    required this.categories,
    required this.monthlyTrend,
  });

  /// Persentase penggunaan total anggaran.
  double get usagePercentage {
    if (totalBudget <= 0) return 0;
    return (budgetedActual / totalBudget) * 100;
  }

  /// Daftar kategori dengan pengeluaran terbesar.
  List<ReportCategoryModel> get largestExpenses {
    final result = [...categories];

    result.sort(
      (a, b) => b.actualAmount.compareTo(a.actualAmount),
    );

    return result;
  }

  /// Jumlah kategori yang melampaui anggaran.
  int get overBudgetCount {
    return categories.where((item) => item.isOverBudget).length;
  }

  /// Jumlah kategori yang belum memiliki anggaran.
  int get unbudgetedCount {
    return categories.where((item) => !item.isBudgeted).length;
  }
}
