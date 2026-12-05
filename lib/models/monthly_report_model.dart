
import 'loan_budget_model.dart';

/// Data laporan pengeluaran per kategori kebutuhan rumah tangga.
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

  double get remainingAmount => budgetAmount - actualAmount;

  double get usagePercentage {
    if (budgetAmount <= 0) return 0;
    return (actualAmount / budgetAmount) * 100;
  }

  bool get isBudgeted => budgetAmount > 0;

  bool get isOverBudget => isBudgeted && actualAmount > budgetAmount;

  bool get isAtLimit => isBudgeted && actualAmount >= budgetAmount;
}

/// Data tren pengeluaran dan anggaran bulanan.
class MonthlyTrendModel {
  final DateTime period;
  final double totalExpense;
  final double totalBudget;

  // Rincian anggaran dan pengeluaran cicilan utang.
  final double totalLoanBudget;
  final double totalLoanExpense;

  const MonthlyTrendModel({
    required this.period,
    required this.totalExpense,
    required this.totalBudget,
    this.totalLoanBudget = 0,
    this.totalLoanExpense = 0,
  });

  // Anggaran kebutuhan rumah tangga.
  double get householdBudget => totalBudget - totalLoanBudget;

  // Pengeluaran selain cicilan utang.
  double get householdExpense => totalExpense - totalLoanExpense;
}

/// Data lengkap laporan keuangan bulanan.
class MonthlyReportModel {
  final DateTime period;

  /// Total gabungan anggaran kebutuhan dan cicilan utang.
  final double totalBudget;

  /// Total seluruh pengeluaran bersih, termasuk cicilan utang.
  final double totalActual;

  /// Pengeluaran pada kategori kebutuhan yang memiliki anggaran.
  final double budgetedActual;

  /// Sisa total anggaran setelah dikurangi realisasi beranggaran.
  final double remainingBudget;

  /// Total anggaran kebutuhan rumah tangga.
  final double totalHouseholdBudget;

  /// Total anggaran cicilan utang.
  final double totalLoanBudget;

  /// Pengeluaran kebutuhan rumah tangga.
  final double householdActual;

  /// Pembayaran cicilan utang bersih setelah pembalikan.
  final double loanActual;

  /// Daftar rincian anggaran cicilan berdasarkan pinjaman.
  final List<LoanBudgetModel> loanBudgets;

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
    this.totalHouseholdBudget = 0,
    this.totalLoanBudget = 0,
    this.householdActual = 0,
    this.loanActual = 0,
    this.loanBudgets = const [],
  });

  /// Persentase penggunaan seluruh anggaran.
  double get usagePercentage {
    if (totalBudget <= 0) return 0;
    return (budgetedActual / totalBudget) * 100;
  }

  /// Sisa anggaran kebutuhan rumah tangga.
  double get householdRemainingBudget {
    return totalHouseholdBudget -
        categories.fold<double>(
          0,
          (total, item) => total + item.actualAmount,
        );
  }

  /// Sisa anggaran cicilan utang.
  double get loanRemainingBudget {
    return totalLoanBudget - loanActual;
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
