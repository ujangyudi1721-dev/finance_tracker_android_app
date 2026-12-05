
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/loan_budget_model.dart';
import 'household_service.dart';

class LoanBudgetService {
  final SupabaseClient _supabase = Supabase.instance.client;

  // =====================================================
  // MENDAPATKAN KONTEKS PENGGUNA DAN RUMAH TANGGA
  // =====================================================

  Future<Map<String, String>> _getContext() async {
    final user = _supabase.auth.currentUser;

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

  // =====================================================
  // VALIDASI AKSES OWNER
  // =====================================================

  Future<Map<String, String>> _getOwnerContext() async {
    final context = await _getContext();

    if (context['role'] != 'owner') {
      throw Exception(
        'Hanya Owner yang dapat mengelola anggaran cicilan.',
      );
    }

    return context;
  }

  // =====================================================
  // MENGAMBIL ANGGARAN CICILAN BULANAN
  // =====================================================

  Future<List<LoanBudgetModel>> getLoanBudgets({
    required DateTime period,
  }) async {
    final context = await _getContext();

    final firstDay = DateTime(period.year, period.month, 1);

    final periodString =
        '${firstDay.year.toString().padLeft(4, '0')}-'
        '${firstDay.month.toString().padLeft(2, '0')}-01';

    final response = await _supabase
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
        .eq('household_id', context['household_id']!)
        .eq('periode', periodString)
        .order('periode', ascending: true);

    return (response as List)
        .map(
          (item) => LoanBudgetModel.fromMap(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }

  // =====================================================
  // MENGUBAH ANGGARAN CICILAN SECARA MANUAL
  // KHUSUS OWNER
  // =====================================================

  Future<LoanBudgetModel> updateLoanBudget({
    required String id,
    required double amount,
  }) async {
    final context = await _getOwnerContext();

    if (!amount.isFinite || amount < 0) {
      throw Exception(
        'Nominal anggaran tidak boleh negatif atau tidak valid.',
      );
    }

    final response = await _supabase
        .from('loan_budgets')
        .update({
          'jumlah_anggaran': amount,
          'is_manual_override': true,
        })
        .eq('id', id)
        .eq('household_id', context['household_id']!)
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
        .single();

    return LoanBudgetModel.fromMap(response);
  }
}
