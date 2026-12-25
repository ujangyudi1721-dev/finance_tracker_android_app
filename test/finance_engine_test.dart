import 'package:finance_tracker_app/engine/finance_engine.dart';
import 'package:finance_tracker_app/models/transaction_model.dart';
import 'package:flutter_test/flutter_test.dart';

TransactionModel tx(
  String type,
  String account,
  double amount, {
  String? loanId,
  String? loanTransactionRole,
}) {
  return TransactionModel(
    loanId: loanId,
    loanTransactionRole: loanTransactionRole,
    id: 1,
    date: DateTime(2026, 1, 1),
    type: type,
    category: 'test',
    amount: amount,
    account: account,
    note: '',
  );
}

void main() {
  group('FinanceEngine - Perhitungan', () {
    test('income adds to the total and to the account', () {
      final r = FinanceEngine.process([tx('income', 'cash', 100000)]);

      expect(r.totalIncome, 100000);
      expect(r.accounts['cash'], 100000);
      expect(r.balance, 100000);
    });

    test('expense subtracts from the account', () {
      final r = FinanceEngine.process([
        tx('income', 'cash', 100000),
        tx('expense', 'cash', 30000),
      ]);

      expect(r.totalExpense, 30000);
      expect(r.accounts['cash'], 70000);
      expect(r.balance, 70000);
    });

    test('a transfer moves money and keeps the totals', () {
      final r = FinanceEngine.process([
        tx('income', 'cash', 100000),
        tx('transfer', 'cash', -40000),
        tx('transfer', 'cimb', 40000),
      ]);

      expect(r.accounts['cash'], 60000);
      expect(r.accounts['cimb'], 40000);
      expect(r.totalIncome, 100000);
      expect(r.totalAssets, 100000);
      expect(r.difference, 0);
    });

    test('an unknown account counts in the totals but not in any account', () {
      final r = FinanceEngine.process([tx('income', 'paypal', 50000)]);

      expect(r.totalIncome, 50000);
      expect(r.totalAssets, 0);
      expect(r.difference, 50000);
    });

    test('type and account are read in a forgiving way', () {
      final model = TransactionModel.fromMap({
        'id': 1,
        'tanggal': '2026-01-01',
        'tipe': ' Income ',
        'kategori': 'x',
        'jumlah': 25000,
        'akun': ' CASH ',
        'keterangan': '',
      });

      final r = FinanceEngine.process([model]);

      expect(r.accounts['cash'], 25000);
    });

    test('debt disbursement updates account and reconsies balance', () {
      final r = FinanceEngine.process([
        tx(
          'income',
          'cash',
          100000,
          loanId: 'loan-test-001',
          loanTransactionRole: 'debt_disbursement',
        ),
      ]);

      expect(r.totalIncome, 0);
      expect(r.loanCashIn, 100000);
      expect(r.accounts['cash'], 100000);
      expect(r.loanNetCashFlow, 100000);
      expect(r.difference, 0);
    });

    test('debt disbursement is loan cash in, not household income', () {
      final r = FinanceEngine.process([
        tx(
          'income',
          'cash',
          50000,
          loanId: 'loan-001',
          loanTransactionRole: 'debt_disbursement',
        ),
      ]);

      expect(r.totalIncome, 0);
      expect(r.loanCashIn, 50000);
      expect(r.loanCashOut, 0);
      expect(r.accounts['cash'], 50000);
    });

    test('debt payment reversal is loan cash in, not household income', () {
      final r = FinanceEngine.process([
        tx(
          'income',
          'cash',
          50000,
          loanId: 'loan-003',
          loanTransactionRole: 'debt_payment_reversal',
        ),
      ]);

      expect(r.totalIncome, 0);
      expect(r.loanCashIn, 50000);
      expect(r.loanCashOut, 0);
      expect(r.accounts['cash'], 50000);
    });

    test('receivable disbursement is loan cash out, not household expense', () {
      final r = FinanceEngine.process([
        tx(
          'expense',
          'cash',
          250000,
          loanId: 'loan-004',
          loanTransactionRole: 'receivable_disbursement',
        ),
      ]);

      expect(r.totalExpense, 0);
      expect(r.loanCashIn, 0);
      expect(r.loanCashOut, 250000);
      expect(r.accounts['cash'], -250000);
    });

    test('receivable payment is loan cash in, not household income', () {
      final r = FinanceEngine.process([
        tx(
          'income',
          'cash',
          250000,
          loanId: 'loan-005',
          loanTransactionRole: 'receivable_payment',
        ),
      ]);

      expect(r.totalIncome, 0);
      expect(r.loanCashIn, 250000);
      expect(r.loanCashOut, 0);
      expect(r.accounts['cash'], 250000);
    });

    test(
      'receivable payment reversal is loan cash out, not household expense',
      () {
        final r = FinanceEngine.process([
          tx(
            'expense',
            'cash',
            75000,
            loanId: 'loan-006',
            loanTransactionRole: 'receivable_payment_reversal',
          ),
        ]);

        expect(r.totalExpense, 0);
        expect(r.loanCashIn, 0);
        expect(r.loanCashOut, 75000);
        expect(r.accounts['cash'], -75000);
      },
    );

    test('ignores loan transaction with invalid role', () {
  final r = FinanceEngine.process([
    tx(
      'income',
      'cash',
      100000,
      loanId: 'loan-010',
      loanTransactionRole: 'unknown_role',
    ),
  ]);

  expect(r.totalIncome, 0);
  expect(r.totalExpense, 0);
  expect(r.loanCashIn, 0);
  expect(r.loanCashOut, 0);
  expect(r.accounts['cash'], 0);
});

test('ignores loan transaction with incorrect type', () {
  final r = FinanceEngine.process([
    tx(
      'income',
      'cash',
      150000,
      loanId: 'loan-011',
      loanTransactionRole: 'debt_payment',
    ),
  ]);

  expect(r.totalIncome, 0);
  expect(r.totalExpense, 0);
  expect(r.loanCashIn, 0);
  expect(r.loanCashOut, 0);
  expect(r.accounts['cash'], 0);
});

test('ignores loan role without loanId', () {
  final r = FinanceEngine.process([
    tx(
      'expense',
      'cash',
      100000,
      loanTransactionRole: 'debt_payment',
    ),
  ]);

  expect(r.totalIncome, 0);
  expect(r.totalExpense, 0);
  expect(r.loanCashIn, 0);
  expect(r.loanCashOut, 0);
  expect(r.accounts['cash'], 0);
});

test('ignores loan transaction without role', () {
  final r = FinanceEngine.process([
    tx(
      'expense',
      'cash',
      100000,
      loanId: 'loan-012',
    ),
  ]);

  expect(r.totalIncome, 0);
  expect(r.totalExpense, 0);
  expect(r.loanCashIn, 0);
  expect(r.loanCashOut, 0);
  expect(r.accounts['cash'], 0);
});

 test('debt payment is loan cash out, not household expense', () {
      final r = FinanceEngine.process([
        tx(
          'expense',
          'cash',
          25000,
          loanId: 'loan-002',
          loanTransactionRole: 'debt_payment',
        ),
      ]);

      expect(r.totalExpense, 0);
      expect(r.loanCashIn, 0);
      expect(r.loanCashOut, 25000);
      expect(r.accounts['cash'], -25000);
    });

test('ignores zero and negative transaction amounts', () {
  final result = FinanceEngine.process([
    tx('income', 'cash', 100000),
    tx('income', 'cash', 0),
    tx('expense', 'cash', -50000),
  ], accountCodes: ['cash']);

  expect(result.totalIncome, 100000);
  expect(result.totalExpense, 0);
  expect(result.accounts['cash'], 100000);
});

test('ignores invalid income and expense amounts', () {
  final result = FinanceEngine.process([
    tx('income', 'cash', 100000),
    tx('income', 'cash', -20000),
    tx('expense', 'cash', 0),
    tx('expense', 'cash', -30000),
  ], accountCodes: ['cash']);

  expect(result.totalIncome, 100000);
  expect(result.totalExpense, 0);
  expect(result.accounts['cash'], 100000);
});

test('ignores non-finite transaction amounts', () {
  final result = FinanceEngine.process([
    tx('income', 'cash', 100000),
    tx('income', 'cash', double.nan),
    tx('expense', 'cash', double.infinity),
  ], accountCodes: ['cash']);

  expect(result.totalIncome, 100000);
  expect(result.totalExpense, 0);
  expect(result.accounts['cash'], 100000);
});


test('ignores unknown transaction type', () {
  final r = FinanceEngine.process([
    tx('deposit', 'cash', 50000),
  ]);

  expect(r.totalIncome, 0);
  expect(r.totalExpense, 0);
  expect(r.accounts['cash'], 0);
  expect(r.totalAssets, 0);
});


test('unknown account transfer does not change known account balances', () {
  final r = FinanceEngine.process([
    tx('income', 'cash', 100000),
    tx('transfer', 'paypal', -40000),
  ], accountCodes: ['cash', 'cimb']);

  expect(r.accounts['cash'], 100000);
  expect(r.accounts['cimb'], 0);
  expect(r.totalIncome, 100000);
  expect(r.totalExpense, 0);
  expect(r.totalAssets, 100000);
  expect(r.difference, 0);
});

  });

  group('FinanceEngine - Validasi Transaksi', () {
    test('detects an unknown account', () {
      final issues = FinanceEngine.validateTransactions([
        tx('income', 'paypal', 50000),
      ]);

      expect(issues, isNotEmpty);
      expect(
        issues.any((issue) => issue.message.contains('tidak dikenal')),
        isTrue,
      );
    });

    test('detects a zero transaction amount', () {
      final issues = FinanceEngine.validateTransactions([
        tx('income', 'cash', 0),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('tidak boleh nol')),
        isTrue,
      );
    });

    test('detects negative income', () {
      final issues = FinanceEngine.validateTransactions([
        tx('income', 'cash', -50000),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('harus positif')),
        isTrue,
      );
    });

    test('detects negative expense', () {
      final issues = FinanceEngine.validateTransactions([
        tx('expense', 'cash', -30000),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('harus positif')),
        isTrue,
      );
    });

    test('detects an unknown transaction type', () {
      final issues = FinanceEngine.validateTransactions([
        tx('deposit', 'cash', 50000),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('tidak dikenal')),
        isTrue,
      );
    });

    test('allows positive and negative transfer amounts', () {
      final issues = FinanceEngine.validateTransactions([
        tx('transfer', 'cash', -40000),
        tx('transfer', 'cimb', 40000),
      ]);

      expect(issues, isEmpty);
    });

    test('detects an invalid non-finite amount', () {
      final issues = FinanceEngine.validateTransactions([
        tx('income', 'cash', double.nan),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('tidak valid')),
        isTrue,
      );
    });
    test('detects an unknown loan transaction role', () {
      final issues = FinanceEngine.validateTransactions([
        tx(
          'income',
          'cash',
          100000,
          loanId: 'loan-007',
          loanTransactionRole: 'unknown_role',
        ),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('tidak dikenal')),
        isTrue,
      );
    });

    test('detects a loan role without loanId', () {
      final issues = FinanceEngine.validateTransactions([
        tx('expense', 'cash', 100000, loanTransactionRole: 'debt_payment'),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('tidak memiliki loanId')),
        isTrue,
      );
    });

    test('detects a loan transaction without role', () {
      final issues = FinanceEngine.validateTransactions([
        tx('expense', 'cash', 100000, loanId: 'loan-008'),
      ]);

      expect(
        issues.any((issue) => issue.message.contains('tidak memiliki role')),
        isTrue,
      );
    });

test('detects an incorrect transaction type for loan role', () {
  final issues = FinanceEngine.validateTransactions([
    tx(
      'income',
      'cash',
      100000,
      loanId: 'loan-009',
      loanTransactionRole: 'debt_payment',
    ),
  ]);

  expect(
    issues.any((issue) => issue.message.contains('tidak sesuai dengan role')),
    isTrue,
  );
});

  });
}
