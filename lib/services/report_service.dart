import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:finance_tracker_app/models/transaction_model.dart';
import '../models/loan_budget_model.dart';
import '../models/monthly_report_model.dart';
import 'household_service.dart';

class ReportService {
  static final SupabaseClient _db = Supabase.instance.client;

  /// Mengambil laporan bulanan beserta tren enam bulan terakhir.
  static Future<MonthlyReportModel> getMonthlyReport({
    required DateTime period,
  }) async {
    final household = await HouseholdService.getMyHousehold();

    if (household == null) {
      throw Exception('Data rumah tangga tidak ditemukan.');
    }

    final householdId = household['id'] as String;

    final selectedMonth = DateTime(period.year, period.month);
    final selectedMonthKey = _monthKey(selectedMonth);

    final trendStart = DateTime(selectedMonth.year, selectedMonth.month - 5, 1);

    final nextMonth = DateTime(selectedMonth.year, selectedMonth.month + 1, 1);

    final trendStartString = _formatDate(trendStart);
    final nextMonthString = _formatDate(nextMonth);

    // =========================================================
    // 1. ANGGARAN KEBUTUHAN RUMAH TANGGA
    // =========================================================

    final budgetRows = await _db
        .from('budgets')
        .select(
          'category_id, jumlah_anggaran, periode, '
          'transaction_categories!budgets_category_household_fkey(nama)',
        )
        .eq('household_id', householdId)
        .gte('periode', trendStartString)
        .lt('periode', nextMonthString);

    final Map<String, double> monthlyHouseholdBudgets = {};
    final Map<String, double> selectedBudgets = {};
    final Map<String, String> selectedBudgetCategoryNames = {};

    for (final row in budgetRows) {
      final categoryId = row['category_id']?.toString();

      if (categoryId == null || categoryId.isEmpty) {
        continue;
      }

      final amount = _toDouble(row['jumlah_anggaran']);
      final budgetPeriod = DateTime.parse(row['periode'].toString());
      final key = _monthKey(budgetPeriod);

      monthlyHouseholdBudgets[key] =
          (monthlyHouseholdBudgets[key] ?? 0) + amount;

      if (key == selectedMonthKey) {
        selectedBudgets[categoryId] = amount;

        final relation = row['transaction_categories'];

        if (relation is Map) {
          selectedBudgetCategoryNames[categoryId] =
              (relation['nama'] as String? ?? '').trim();
        }
      }
    }

    // =========================================================
    // 2. ANGGARAN CICILAN UTANG
    // =========================================================

    final loanBudgetRows = await _db
        .from('loan_budgets')
        .select('''
          id,
          household_id,
          loan_id,
          periode,
          jumlah_anggaran,
          is_manual_override,
          updated_at,
          loans!loan_budgets_loan_id_fkey (
            nama,
            pihak_terkait,
            status
          )
        ''')
        .eq('household_id', householdId)
        .gte('periode', trendStartString)
        .lt('periode', nextMonthString);

    final Map<String, double> monthlyLoanBudgets = {};
    final List<LoanBudgetModel> selectedLoanBudgets = [];

    for (final row in loanBudgetRows) {
      final amount = _toDouble(row['jumlah_anggaran']);
      final budgetPeriod = DateTime.parse(row['periode'].toString());
      final key = _monthKey(budgetPeriod);

      monthlyLoanBudgets[key] = (monthlyLoanBudgets[key] ?? 0) + amount;

      if (key == selectedMonthKey) {
        selectedLoanBudgets.add(
          LoanBudgetModel.fromMap(Map<String, dynamic>.from(row)),
        );
      }
    }

    // =========================================================
    // 3. TRANSAKSI PENGELUARAN ENAM BULAN
    // =========================================================

    final Map<String, double> monthlyHouseholdExpenses = {};
    final Map<String, double> monthlyLoanExpenses = {};

    final Map<String, _CategoryAccumulator> categoryTotals = {};

    int offset = 0;
    const int pageSize = 1000;

    while (true) {
      final transactionRows = await _db
          .from('transactions')
          .select('''
            tanggal,
            tipe,
            category_id,
            kategori,
            jumlah,
            loan_id,
            loan_transaction_role
          ''')
          .eq('household_id', householdId)
          .eq('tipe', 'expense')
          .gte('tanggal', trendStartString)
          .lt('tanggal', nextMonthString)
          .order('tanggal')
          .range(offset, offset + pageSize - 1);

      if (transactionRows.isEmpty) {
        break;
      }

      for (final row in transactionRows) {
        final date = DateTime.parse(row['tanggal'].toString());
        final amount = _toDouble(row['jumlah']);

        // Nominal pembalikan cicilan harus positif
        if (amount <= 0) {
          continue;
        }

        final monthKey = _monthKey(date);

        final loanRole = row['loan_transaction_role']?.toString();
        final loanId = row['loan_id']?.toString();

        // Transaksi dengan role pinjaman wajib memiliki loanId.
        if (loanRole != null && loanRole.trim().isNotEmpty) {
          if (loanId == null || loanId.trim().isEmpty) {
            continue;
          }

          if (!TransactionModel.validLoanTransactionRoles.contains(loanRole)) {
            continue;
          }
          final expectedType = TransactionModel.loanRoleTransactionTypes[loanRole];
          if (row['tipe']?.toString().trim().toLowerCase() != expectedType) {
            continue;
          }
        }

        // Pembayaran cicilan utang dipisahkan dari kebutuhan.
        if (loanRole == 'debt_payment') {
          monthlyLoanExpenses[monthKey] =
              (monthlyLoanExpenses[monthKey] ?? 0) + amount;
          continue;
        }

        // Pemberian piutang bukan pengeluaran kebutuhan.
        // Transaksi ini merupakan perpindahan aset menjadi piutang.
        if (loanRole == 'receivable_disbursement') {
          continue;
        }

        // Pembalikan penerimaan piutang bukan pengeluaran kebutuhan.
        if (loanRole == 'receivable_payment_reversal') {
          continue;
        }

        // Pengeluaran rumah tangga biasa
        monthlyHouseholdExpenses[monthKey] =
            (monthlyHouseholdExpenses[monthKey] ?? 0) + amount;

        // Rincian kategori hanya untuk bulan terpilih.
        if (monthKey != selectedMonthKey) {
          continue;
        }

        final rawCategoryId = row['category_id']?.toString();

        final categoryName = (row['kategori'] as String? ?? 'Tanpa kategori')
            .trim();

        final categoryKey = _categoryKey(rawCategoryId, categoryName);

        final accumulator = categoryTotals.putIfAbsent(
          categoryKey,
          () => _CategoryAccumulator(
            categoryId: rawCategoryId ?? '',
            categoryName: categoryName.isEmpty
                ? 'Tanpa kategori'
                : categoryName,
          ),
        );

        accumulator.actualAmount += amount;
      }

      if (transactionRows.length < pageSize) {
        break;
      }

      offset += pageSize;
    }

    // =========================================================
    // 4. TRANSAKSI PEMBALIKAN PEMBAYARAN CICILAN
    // =========================================================

    offset = 0;

    while (true) {
      final reversalRows = await _db
          .from('transactions')
          .select('tanggal, jumlah, loan_id')
          .eq('household_id', householdId)
          .eq('tipe', 'income')
          .eq('loan_transaction_role', 'debt_payment_reversal')
          .gte('tanggal', trendStartString)
          .lt('tanggal', nextMonthString)
          .order('tanggal')
          .range(offset, offset + pageSize - 1);

      if (reversalRows.isEmpty) {
        break;
      }

      for (final row in reversalRows) {
        final loanId = row['loan_id']?.toString();

        // Pembalikan cicilan wajib terhubung dengan pinjaman.
        if (loanId == null || loanId.trim().isEmpty) {
          continue;
        }

        final date = DateTime.parse(row['tanggal'].toString());
        final amount = _toDouble(row['jumlah']);

        // Nominal pembalikan cicilan harus positif
        if (amount <= 0) {
          continue;
        }
        final monthKey = _monthKey(date);

        // Pembalikan mengurangi realisasi cicilan
        // pada bulan terjadinya pembalikan.
        monthlyLoanExpenses[monthKey] =
            (monthlyLoanExpenses[monthKey] ?? 0) - amount;
      }

      if (reversalRows.length < pageSize) {
        break;
      }

      offset += pageSize;
    }

    // =========================================================
    // 5. MASUKKAN ANGGARAN KE RINCIAN KATEGORI
    // =========================================================

    for (final entry in selectedBudgets.entries) {
      final categoryId = entry.key;
      final budgetAmount = entry.value;

      final categoryKey = _categoryKey(categoryId, '');

      final categoryName =
          selectedBudgetCategoryNames[categoryId] ?? 'Kategori tidak diketahui';

      final accumulator = categoryTotals.putIfAbsent(
        categoryKey,
        () => _CategoryAccumulator(
          categoryId: categoryId,
          categoryName: categoryName,
        ),
      );

      accumulator.budgetAmount = budgetAmount;

      if (accumulator.categoryName.isEmpty ||
          accumulator.categoryName == 'Tanpa kategori') {
        accumulator.categoryName = categoryName;
      }
    }

    // =========================================================
    // 6. BENTUK DAFTAR KATEGORI
    // =========================================================

    final categories = categoryTotals.values.map((item) {
      return ReportCategoryModel(
        categoryId: item.categoryId,
        categoryName: item.categoryName,
        budgetAmount: item.budgetAmount,
        actualAmount: item.actualAmount,
      );
    }).toList();

    categories.sort((a, b) => b.actualAmount.compareTo(a.actualAmount));

    // =========================================================
    // 7. HITUNG RINGKASAN BULAN TERPILIH
    // =========================================================

    final totalHouseholdBudget = selectedBudgets.values.fold<double>(
      0,
      (total, amount) => total + amount,
    );

    final totalLoanBudget = monthlyLoanBudgets[selectedMonthKey] ?? 0;

    final totalBudget = totalHouseholdBudget + totalLoanBudget;

    final householdActual = monthlyHouseholdExpenses[selectedMonthKey] ?? 0;

    final loanActual = monthlyLoanExpenses[selectedMonthKey] ?? 0;

    final totalActual = householdActual + loanActual;

    final budgetedActual = categories
        .where((category) => category.isBudgeted)
        .fold<double>(0, (total, category) => total + category.actualAmount);

    // Sisa anggaran memperhitungkan realisasi kategori beranggaran
    // dan realisasi pembayaran cicilan.
    final remainingBudget = totalBudget - householdActual - loanActual;

    // =========================================================
    // 8. BENTUK TREN ENAM BULAN
    // =========================================================

    final List<MonthlyTrendModel> monthlyTrend = [];

    for (int i = 0; i < 6; i++) {
      final month = DateTime(trendStart.year, trendStart.month + i, 1);

      final key = _monthKey(month);

      final householdBudget = monthlyHouseholdBudgets[key] ?? 0;

      final loanBudget = monthlyLoanBudgets[key] ?? 0;

      final householdExpense = monthlyHouseholdExpenses[key] ?? 0;

      final loanExpense = monthlyLoanExpenses[key] ?? 0;

      monthlyTrend.add(
        MonthlyTrendModel(
          period: month,
          totalExpense: householdExpense + loanExpense,
          totalBudget: householdBudget + loanBudget,
          totalLoanBudget: loanBudget,
          totalLoanExpense: loanExpense,
        ),
      );
    }

    // =========================================================
    // 9. KEMBALIKAN LAPORAN
    // =========================================================

    return MonthlyReportModel(
      period: selectedMonth,
      totalBudget: totalBudget,
      totalActual: totalActual,
      budgetedActual: budgetedActual,
      remainingBudget: remainingBudget,
      totalHouseholdBudget: totalHouseholdBudget,
      totalLoanBudget: totalLoanBudget,
      householdActual: householdActual,
      loanActual: loanActual,
      loanBudgets: selectedLoanBudgets,
      categories: categories,
      monthlyTrend: monthlyTrend,
    );
  }

  // ===========================================================
  // HELPER FUNCTIONS
  // ===========================================================

  static String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  static String _monthKey(DateTime date) {
    final year = date.year.toString();
    final month = date.month.toString().padLeft(2, '0');

    return '$year-$month';
  }

  static String _categoryKey(String? categoryId, String categoryName) {
    if (categoryId != null && categoryId.isNotEmpty) {
      return 'id:$categoryId';
    }

    return 'name:${categoryName.trim().toLowerCase()}';
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;

    final double? result = value is num ? value.toDouble() : double.tryParse(value.toString());

    if (result == null || !result.isFinite) {
      return 0;
    }
    return result;
  }
}

// =============================================================
// HELPER MODEL UNTUK MENGUMPULKAN DATA KATEGORI
// =============================================================

class _CategoryAccumulator {
  final String categoryId;
  String categoryName;

  double budgetAmount = 0;
  double actualAmount = 0;

  _CategoryAccumulator({required this.categoryId, required this.categoryName});
}
