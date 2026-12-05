
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/budget_model.dart';
import 'household_service.dart';

/// Service untuk mengelola anggaran keuangan rumah tangga.
class BudgetService {
  static SupabaseClient get _db => Supabase.instance.client;

  /// Mengubah tanggal menjadi tanggal pertama pada bulan tersebut.
  static DateTime _firstDayOfMonth(DateTime date) {
    return DateTime(date.year, date.month, 1);
  }

  /// Format periode menjadi YYYY-MM-DD.
  static String _formatPeriod(DateTime date) {
    final period = _firstDayOfMonth(date);

    return '${period.year.toString().padLeft(4, '0')}-'
        '${period.month.toString().padLeft(2, '0')}-01';
  }

  /// Mengambil identitas rumah tangga dan pengguna.
  static Future<Map<String, String>> _getContext() async {
    final user = _db.auth.currentUser;

    if (user == null) {
      throw Exception('Pengguna belum login.');
    }

    final household = await HouseholdService.getMyHousehold();

    if (household == null || household['id'] == null) {
      throw Exception('Rumah tangga belum ditemukan.');
    }

    return {
      'household_id': household['id'].toString(),
      'user_id': user.id,
      'role': household['role'].toString(),
    };
  }

  /// Memastikan pengguna adalah Owner.
  static Future<Map<String, String>> _getOwnerContext() async {
    final context = await _getContext();

    if (context['role'] != 'owner') {
      throw Exception(
        'Hanya Owner yang dapat mengelola anggaran.',
      );
    }

    return context;
  }

  /// Memvalidasi kategori pengeluaran.
  static Future<void> _validateCategory({
    required String categoryId,
    required String householdId,
  }) async {
    if (categoryId.trim().isEmpty) {
      throw Exception('Silakan pilih kategori anggaran.');
    }

    final category = await _db
        .from('transaction_categories')
        .select('id, nama, tipe, is_active')
        .eq('id', categoryId)
        .eq('household_id', householdId)
        .maybeSingle();

    if (category == null) {
      throw Exception(
        'Kategori tidak ditemukan atau bukan milik rumah tangga ini.',
      );
    }

    if (category['tipe'] != 'expense') {
      throw Exception(
        'Anggaran hanya dapat menggunakan kategori pengeluaran.',
      );
    }

    if (category['is_active'] != true) {
      throw Exception(
        'Kategori sudah tidak aktif. Silakan pilih kategori lain.',
      );
    }
  }

  /// Memvalidasi nominal anggaran.
  static void _validateAmount(double amount) {
    if (!amount.isFinite || amount <= 0) {
      throw Exception(
        'Nominal anggaran harus lebih besar dari nol.',
      );
    }
  }

  // ==========================================================================
  // READ
  // ==========================================================================

  /// Mengambil daftar anggaran dan realisasi pengeluaran per bulan.
  ///
  /// Realisasi dihitung langsung dari tabel transactions.
  static Future<List<BudgetModel>> getBudgets({
    required DateTime period,
  }) async {
    final context = await _getContext();

    final householdId = context['household_id']!;
    final selectedPeriod = _firstDayOfMonth(period);

    final startDate = _formatPeriod(selectedPeriod);
    final endDate = _formatPeriod(
      DateTime(
        selectedPeriod.year,
        selectedPeriod.month + 1,
        1,
      ),
    );

    // Mengambil daftar anggaran beserta nama kategori.
    final budgetRows = await _db
        .from('budgets')
        .select(
          '*, transaction_categories!budgets_category_household_fkey(nama)',
        )
        .eq('household_id', householdId)
        .eq('periode', startDate)
        .order('created_at');

    if (budgetRows.isEmpty) {
      return [];
    }

    // Mengambil transaksi pengeluaran pada bulan yang dipilih.
    const pageSize = 1000;

    final List<dynamic> expenseRows = [];
    var offset = 0;

    while (true) {
      final rows = await _db
          .from('transactions')
          .select('category_id, jumlah')
          .eq('household_id', householdId)
          .eq('tipe', 'expense')
          .gte('tanggal', startDate)
          .lt('tanggal', endDate)
          .range(offset, offset + pageSize - 1);

      if (rows.isEmpty) {
        break;
      }

      expenseRows.addAll(rows);
      offset += rows.length;

      if (rows.length < pageSize) {
        break;
      }
    }

    // Menghitung total pengeluaran berdasarkan kategori.
    final Map<String, double> actualByCategory = {};

    for (final row in expenseRows) {
      final categoryId = row['category_id']?.toString();

      if (categoryId == null || categoryId.isEmpty) {
        continue;
      }

      final amount =
          (row['jumlah'] as num?)?.toDouble() ?? 0;

      actualByCategory[categoryId] =
          (actualByCategory[categoryId] ?? 0) + amount;
    }

    // Menggabungkan anggaran dengan realisasi.
    return budgetRows.map((row) {
      final data = Map<String, dynamic>.from(row);

      final categoryId = data['category_id']?.toString() ?? '';

      data['actual_amount'] =
          actualByCategory[categoryId] ?? 0;

      return BudgetModel.fromMap(data);
    }).toList();
  }

  // ==========================================================================
  // CREATE
  // ==========================================================================

  /// Membuat anggaran baru.
  /// Hanya Owner yang diperbolehkan.
  static Future<void> createBudget({
    required String categoryId,
    required DateTime period,
    required double amount,
  }) async {
    final context = await _getOwnerContext();

    _validateAmount(amount);

    await _validateCategory(
      categoryId: categoryId,
      householdId: context['household_id']!,
    );

    await _db.from('budgets').insert({
      'household_id': context['household_id'],
      'category_id': categoryId,
      'category_tipe': 'expense',
      'periode': _formatPeriod(period),
      'jumlah_anggaran': amount,
      'created_by': context['user_id'],
    });
  }

  // ==========================================================================
  // UPDATE
  // ==========================================================================

  /// Mengubah anggaran yang sudah ada.
  /// Hanya Owner yang diperbolehkan.
  static Future<void> updateBudget({
    required String id,
    required String categoryId,
    required DateTime period,
    required double amount,
  }) async {
    final context = await _getOwnerContext();

    _validateAmount(amount);

    await _validateCategory(
      categoryId: categoryId,
      householdId: context['household_id']!,
    );

    final rows = await _db
        .from('budgets')
        .update({
          'category_id': categoryId,
          'category_tipe': 'expense',
          'periode': _formatPeriod(period),
          'jumlah_anggaran': amount,
        })
        .eq('id', id)
        .eq('household_id', context['household_id']!)
        .select('id');

    if (rows.isEmpty) {
      throw Exception(
        'Anggaran tidak ditemukan atau tidak dapat diubah.',
      );
    }
  }

  // ==========================================================================
  // DELETE
  // ==========================================================================

  /// Menghapus anggaran.
  /// Hanya Owner yang diperbolehkan.
  static Future<void> deleteBudget(String id) async {
    final context = await _getOwnerContext();

    final rows = await _db
        .from('budgets')
        .delete()
        .eq('id', id)
        .eq('household_id', context['household_id']!)
        .select('id');

    if (rows.isEmpty) {
      throw Exception(
        'Anggaran tidak ditemukan atau tidak dapat dihapus.',
      );
    }
  }
}
