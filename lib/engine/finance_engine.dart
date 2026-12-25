import '../config/account_config.dart';
import '../models/transaction_model.dart';

/// Menyimpan informasi masalah yang ditemukan pada transaksi.
class FinanceIssue {
  final String transactionId;
  final String message;

  const FinanceIssue({required this.transactionId, required this.message});

  @override
  String toString() {
    return 'Transaksi $transactionId: $message';
  }
}

/// Hasil dari seluruh perhitungan keuangan.
class FinanceResult {
  final double totalIncome;
  final double totalExpense;

  // Arus kas pinjaman.
  final double loanCashIn;
  final double loanCashOut;

  // Saldo setiap rekening.
  final Map<String, double> accounts;

  const FinanceResult({
    required this.totalIncome,
    required this.totalExpense,
    required this.loanCashIn,
    required this.loanCashOut,
    required this.accounts,
  });

  double get balance => totalIncome - totalExpense;

  double get loanNetCashFlow => loanCashIn - loanCashOut;

  double get totalAssets =>
      accounts.values.fold<double>(0, (sum, value) => sum + value);

  double get difference => balance + loanNetCashFlow - totalAssets;
}

/// Mesin utama perhitungan keuangan.
class FinanceEngine {
  /// Mengambil daftar rekening yang dianggap valid.
  ///
  /// Jika accountCodes tidak diberikan, gunakan AccountConfig.
  /// Jika diberikan, gunakan daftar dari database.
  static Set<String> _getKnownAccounts(List<String> accountCodes) {
    final source = accountCodes.isEmpty
        ? AccountConfig.accounts.keys.toList()
        : accountCodes;

    return source
        .map((code) => code.trim().toLowerCase())
        .where((code) => code.isNotEmpty)
        .toSet();
  }

  /// Memproses transaksi dan menghitung saldo setiap rekening.
  ///
  /// Transaksi pinjaman dipisahkan dari pendapatan dan
  /// pengeluaran rumah tangga, tetapi tetap memengaruhi
  /// saldo rekening jika rekeningnya dikenal.
  ///
  /// Transaksi dengan rekening tidak dikenal tetap dihitung
  /// dalam total, tetapi tidak dimasukkan ke saldo rekening.
  static FinanceResult process(
    List<TransactionModel> transactions, {
    List<String> accountCodes = const [],
  }) {
    final knownAccounts = _getKnownAccounts(accountCodes);

    // Saldo awal seluruh rekening valid adalah nol.
    final Map<String, double> accounts = {
      for (final code in knownAccounts) code: 0,
    };

    double totalIncome = 0;
    double totalExpense = 0;

    double loanCashIn = 0;
    double loanCashOut = 0;

    for (final t in transactions) {
      // Nominal tidak boleh nol atau tidak finite.
      if (!t.amount.isFinite || t.amount == 0) {
        continue;
      }

      // Income dan Expense tidak boleh negatif.
      if ((t.type.trim().toLowerCase() == 'income' ||
              t.type.trim().toLowerCase() == 'expense') &&
          t.amount < 0) {
        continue;
      }

      final type = t.type.trim().toLowerCase();
      final account = t.account.trim().toLowerCase();

      if (!['income', 'expense', 'transfer'].contains(type)) {
        continue;
      }

      final isKnownAccount = knownAccounts.contains(account);
      final isLoan = t.isLoanTransaction;

      // Role pinjaman tidak boleh ada tanpa loanId.
      if (!isLoan && t.hasLoanRole) {
        continue;
      }

      // Transaksi yang terhubung dengan pinjaman wajib valid.
      if (isLoan && !t.isValidLoanTransaction) {
        continue;
      }

      if (type == 'income') {
        // Pisahkan pendapatan biasa dan arus kas pinjaman.
        if (isLoan) {
          loanCashIn += t.amount;
        } else {
          totalIncome += t.amount;
        }

        // Hanya rekening yang dikenal yang diperbarui.
        if (isKnownAccount) {
          accounts[account] = accounts[account]! + t.amount;
        }
      } else if (type == 'expense') {
        if (isLoan) {
          loanCashOut += t.amount;
        } else {
          totalExpense += t.amount;
        }

        if (isKnownAccount) {
          accounts[account] = accounts[account]! - t.amount;
        }
      } else if (type == 'transfer') {
        // Transfer hanya mengubah saldo rekening.
        if (isKnownAccount) {
          accounts[account] = accounts[account]! + t.amount;
        }
      }
    }

    return FinanceResult(
      totalIncome: totalIncome,
      totalExpense: totalExpense,
      loanCashIn: loanCashIn,
      loanCashOut: loanCashOut,
      accounts: accounts,
    );
  }

  /// Memvalidasi seluruh transaksi.
  static List<FinanceIssue> validateTransactions(
    List<TransactionModel> transactions, {
    List<String> accountCodes = const [],
  }) {
    final List<FinanceIssue> issues = [];

    final knownAccounts = _getKnownAccounts(accountCodes);

    for (final t in transactions) {
      final transactionId = t.id?.toString() ?? 'Tidak diketahui';

      final account = t.account.trim().toLowerCase();
      final type = t.type.trim().toLowerCase();

      // Validasi rekening kosong.
      if (account.isEmpty) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message: 'Kode akun tidak boleh kosong.',
          ),
        );
      }
      // Validasi rekening tidak dikenal.
      else if (!knownAccounts.contains(account)) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message: 'Kode akun "$account" tidak dikenal.',
          ),
        );
      }

      // Validasi nominal tidak valid.
      if (!t.amount.isFinite) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message: 'Nominal transaksi tidak valid.',
          ),
        );
        continue;
      }

      if (t.amount == 0) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message: 'Nominal transaksi tidak boleh nol.',
          ),
        );
      }

      // Income dan expense tidak boleh bernilai negatif.
      if ((type == 'income' || type == 'expense') && t.amount < 0) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message: 'Nominal pendapatan/pengeluaran harus positif.',
          ),
        );
      }

      // Validasi jenis transaksi.
      if (!['income', 'expense', 'transfer'].contains(type)) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message: 'Jenis transaksi "$type" tidak dikenal.',
          ),
        );
      }

      // Role pinjaman tidak boleh ada tanpa loanId.
      if (!t.isLoanTransaction && t.hasLoanRole) {
        issues.add(
          FinanceIssue(
            transactionId: transactionId,
            message:
                'Transaksi memiliki role pinjaman "${t.loanTransactionRole}" tetapi tidak memiliki loanId.',
          ),
        );
      }

      // Validasi transaksi yang terhubung dengan pinjaman.
      if (t.isLoanTransaction) {
        // Memeriksa role kosong.
        if (t.loanTransactionRole == null ||
            t.loanTransactionRole!.trim().isEmpty) {
          issues.add(
            FinanceIssue(
              transactionId: transactionId,
              message: 'Transaksi Pinjaman tidak memiliki role.',
            ),
          );
        }
        // Memeriksa role yang tidak dikenal.
        else if (!t.hasValidLoanRole) {
          issues.add(
            FinanceIssue(
              transactionId: transactionId,
              message:
                  'Role transaksi pinjaman "${t.loanTransactionRole}" tidak dikenal.',
            ),
          );
        }
        // memeriksa kesesuaian tipe transaksi dengan role.
        else if (!t.hasValidLoanTransactionType) {
          issues.add(
            FinanceIssue(
              transactionId: transactionId,
              message:
                  'Tipe transaksi "$type" tidak sesuai dengan role "${t.loanTransactionRole}".'
                  'seharusnya "${t.expectedLoanTransactionType}".',
            ),
          );
        }
      }
    }

    return issues;
  }
}
