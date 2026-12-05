
import 'package:supabase_flutter/supabase_flutter.dart';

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
    final trendStart = DateTime(
      selectedMonth.year,
      selectedMonth.month - 5,
      1,
    );
    final nextMonth = DateTime(
      selectedMonth.year,
      selectedMonth.month + 1,
      1,
    );

    // =========================================================
    // 1. AMBIL DATA ANGGARAN ENAM BULAN TERAKHIR
    // =========================================================

    final budgetRows = await _db
        .from('budgets')
        .select(
          'category_id, jumlah_anggaran, periode, '
          'transaction_categories!budgets_category_household_fkey(nama)',
        )
        .eq('household_id', householdId)
        .gte('periode', _formatDate(trendStart))
        .lt('periode', _formatDate(nextMonth));

    final Map<String, double> monthlyBudgets = {};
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

      monthlyBudgets[key] = (monthlyBudgets[key] ?? 0) + amount;

      if (key == _monthKey(selectedMonth)) {
        selectedBudgets[categoryId] = amount;

        // Ambil nama kategori dari tabel master kategori.
        final relation = row['transaction_categories'];

        if (relation is Map) {
          selectedBudgetCategoryNames[categoryId] =
              (relation['nama'] as String? ?? '').trim();
        }
      }
    }

    // =========================================================
    // 2. AMBIL TRANSAKSI PENGELUARAN ENAM BULAN TERAKHIR
    // =========================================================

    final Map<String, double> monthlyExpenses = {};
    final Map<String, _CategoryAccumulator> categoryTotals = {};

    int offset = 0;
    const int pageSize = 1000;

    while (true) {
      final transactionRows = await _db
          .from('transactions')
          .select(
            'tanggal, category_id, kategori, jumlah',
          )
          .eq('household_id', householdId)
          .eq('tipe', 'expense')
          .gte('tanggal', _formatDate(trendStart))
          .lt('tanggal', _formatDate(nextMonth))
          .order('tanggal')
          .range(offset, offset + pageSize - 1);

      if (transactionRows.isEmpty) {
        break;
      }

      for (final row in transactionRows) {
        final date = DateTime.parse(row['tanggal'].toString());

        final amount = _toDouble(row['jumlah']);

        final monthKey = _monthKey(date);

        monthlyExpenses[monthKey] =
            (monthlyExpenses[monthKey] ?? 0) + amount;

        // Hanya transaksi pada bulan yang dipilih
        // dimasukkan ke rincian kategori laporan.
        if (monthKey != _monthKey(selectedMonth)) {
          continue;
        }

        final rawCategoryId = row['category_id']?.toString();
        final categoryName =
            (row['kategori'] as String? ?? 'Tanpa kategori').trim();

        final categoryKey = _categoryKey(
          rawCategoryId,
          categoryName,
        );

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
    // 3. MASUKKAN DATA ANGGARAN KE RINCIAN KATEGORI
    // =========================================================

    for (final entry in selectedBudgets.entries) {
      final categoryId = entry.key;
      final budgetAmount = entry.value;

      final categoryKey = _categoryKey(
        categoryId,
        '',
      );

      final categoryName =
          selectedBudgetCategoryNames[categoryId] ??
          'Kategori tidak diketahui';

      final accumulator = categoryTotals.putIfAbsent(
        categoryKey,
        () => _CategoryAccumulator(
          categoryId: categoryId,
          categoryName: categoryName,
        ),
      );

      accumulator.budgetAmount = budgetAmount;

      // Jika nama dari transaksi kosong, gunakan nama master kategori.
      if (accumulator.categoryName.isEmpty ||
          accumulator.categoryName == 'Tanpa kategori') {
        accumulator.categoryName = categoryName;
      }
    }

    // =========================================================
    // 4. BENTUK DAFTAR KATEGORI LAPORAN
    // =========================================================

    final categories = categoryTotals.values.map((item) {
      return ReportCategoryModel(
        categoryId: item.categoryId,
        categoryName: item.categoryName,
        budgetAmount: item.budgetAmount,
        actualAmount: item.actualAmount,
      );
    }).toList();

    // Urutkan berdasarkan pengeluaran terbesar.
    categories.sort(
      (a, b) => b.actualAmount.compareTo(a.actualAmount),
    );

    // =========================================================
    // 5. HITUNG RINGKASAN BULAN TERPILIH
    // =========================================================

    final totalBudget = selectedBudgets.values.fold<double>(
      0,
      (total, amount) => total + amount,
    );

    final totalActual = monthlyExpenses[
            _monthKey(selectedMonth)] ??
        0;

    final budgetedActual = categories
        .where((category) => category.isBudgeted)
        .fold<double>(
          0,
          (total, category) => total + category.actualAmount,
        );

    final remainingBudget = totalBudget - budgetedActual;

    // =========================================================
    // 6. BENTUK TREN ENAM BULAN
    // =========================================================

    final List<MonthlyTrendModel> monthlyTrend = [];

    for (int i = 0; i < 6; i++) {
      final month = DateTime(
        trendStart.year,
        trendStart.month + i,
        1,
      );

      final key = _monthKey(month);

      monthlyTrend.add(
        MonthlyTrendModel(
          period: month,
          totalExpense: monthlyExpenses[key] ?? 0,
          totalBudget: monthlyBudgets[key] ?? 0,
        ),
      );
    }

    // =========================================================
    // 7. KEMBALIKAN LAPORAN
    // =========================================================

    return MonthlyReportModel(
      period: selectedMonth,
      totalBudget: totalBudget,
      totalActual: totalActual,
      budgetedActual: budgetedActual,
      remainingBudget: remainingBudget,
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

  static String _categoryKey(
    String? categoryId,
    String categoryName,
  ) {
    if (categoryId != null && categoryId.isNotEmpty) {
      return 'id:$categoryId';
    }

    return 'name:${categoryName.trim().toLowerCase()}';
  }

  static double _toDouble(dynamic value) {
    if (value == null) return 0;

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(value.toString()) ?? 0;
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

  _CategoryAccumulator({
    required this.categoryId,
    required this.categoryName,
  });
}
