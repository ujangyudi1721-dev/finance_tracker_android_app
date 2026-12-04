
import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/account_config.dart';
import '../engine/finance_engine.dart';
import '../services/account_service.dart';
import '../services/transaction_service.dart';
import '../services/auth_service.dart';
import '../services/household_service.dart';
import '../services/notification_service.dart';
import 'transaction_history_page.dart';
import 'notifications_page.dart';

/// Menyimpan hasil pemuatan data dashboard.
class DashboardData {
  final FinanceResult result;
  final List<Map<String, dynamic>> accounts;
  final List transactions;

  const DashboardData({
    required this.result,
    required this.accounts,
    required this.transactions,
  });
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<DashboardData> _future;

  // Stream notifikasi realtime.
  late Stream<List<Map<String, dynamic>>> _notificationsStream;

  late int _selectedMonth;
  late int _selectedYear;

  final NumberFormat _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final List<String> _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  /// Mengambil rekening dan seluruh transaksi rumah tangga.
  Future<DashboardData> _load() async {
    final accounts = await AccountService.getAccounts(
      activeOnly: false,
    );

    final transactions =
        await TransactionService.getAllTransactions();

    final accountCodes = accounts
        .map((account) => account['kode'].toString())
        .toList();

    final result = FinanceEngine.process(
      transactions,
      accountCodes: accountCodes,
    );

    return DashboardData(
      result: result,
      accounts: accounts,
      transactions: transactions,
    );
  }

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _selectedMonth = now.month;
    _selectedYear = now.year;

    _future = _load();

    // Memantau notifikasi pengguna secara realtime.
    _notificationsStream =
        NotificationService.watchNotifications();
  }

  Future<void> _refresh() async {
    final next = _load();

    setState(() {
      _future = next;
    });

    try {
      await next;
    } catch (_) {
      // Kesalahan ditampilkan melalui FutureBuilder.
    }
  }

  String _accountName(
    String code,
    List<Map<String, dynamic>> accounts,
  ) {
    for (final account in accounts) {
      if (account['kode']?.toString() == code) {
        return account['nama']?.toString() ?? code;
      }
    }

    return AccountConfig.nameOf(code);
  }

  String _shortAccountName(
    String code,
    List<Map<String, dynamic>> accounts,
  ) {
    for (final account in accounts) {
      if (account['kode']?.toString() == code) {
        final name = account['nama']?.toString() ?? code;

        if (name.length > 7) {
          return name.substring(0, 7);
        }

        return name;
      }
    }

    return AccountConfig.shortNameOf(code);
  }

  static String _shortNumber(double value) {
    if (value.abs() >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }

    if (value.abs() >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}k';
    }

    return value.toStringAsFixed(0);
  }

  Widget _summaryCard(
    String title,
    double value,
    MaterialColor color,
  ) {
    return Card(
      color: color.shade50,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(color: color.shade800),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                _money.format(value),
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: color.shade800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Mengambil transaksi berdasarkan bulan dan tahun terpilih.
  List _getMonthlyTransactions(List transactions) {
    final result = transactions.where((transaction) {
      return transaction.date.year == _selectedYear &&
          transaction.date.month == _selectedMonth;
    }).toList();

    result.sort((a, b) => b.date.compareTo(a.date));

    return result;
  }

  /// Menghitung pendapatan dan pengeluaran biasa.
  /// Transaksi pinjaman tidak dimasukkan.
  Map<String, double> _getMonthlyTotals(List transactions) {
    double income = 0;
    double expense = 0;

    for (final transaction in transactions) {
      if (transaction.isLoanTransaction) continue;

      if (transaction.type == 'income') {
        income += transaction.amount;
      } else if (transaction.type == 'expense') {
        expense += transaction.amount;
      }
    }

    return {
      'income': income,
      'expense': expense,
    };
  }

  /// Menghitung arus kas pinjaman pada periode terpilih.
  Map<String, double> _getMonthlyLoanCashFlow(
    List transactions,
  ) {
    double cashIn = 0;
    double cashOut = 0;

    for (final transaction in transactions) {
      if (!transaction.isLoanTransaction) continue;

      if (transaction.type == 'income') {
        cashIn += transaction.amount;
      } else if (transaction.type == 'expense') {
        cashOut += transaction.amount;
      }
    }

    return {
      'cashIn': cashIn,
      'cashOut': cashOut,
      'net': cashIn - cashOut,
    };
  }

  /// Menghitung pengeluaran berdasarkan kategori.
  /// Pembayaran pinjaman tidak dimasukkan.
  Map<String, double> _getExpenseCategories(List transactions) {
    final categories = <String, double>{};

    for (final transaction in transactions) {
      if (transaction.type != 'expense') continue;
      if (transaction.isLoanTransaction) continue;

      final category = transaction.category.trim().isEmpty
          ? 'Tanpa Kategori'
          : transaction.category.trim();

      categories[category] =
          (categories[category] ?? 0) + transaction.amount;
    }

    final sortedEntries = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Map.fromEntries(sortedEntries);
  }

  /// Grafik saldo setiap rekening.
  Widget _buildChart(
    FinanceResult result,
    List<Map<String, dynamic>> accounts,
  ) {
    final keys = result.accounts.keys.toList();

    if (keys.isEmpty) {
      return const Center(
        child: Text('Belum ada akun untuk ditampilkan.'),
      );
    }

    var low = 0.0;
    var high = 0.0;

    for (final value in result.accounts.values) {
      low = min(low, value);
      high = max(high, value);
    }

    final span = max(high - low, 1.0);

    return BarChart(
      BarChartData(
        alignment: BarChartAlignment.spaceAround,
        minY: low < 0 ? low - span * 0.15 : 0,
        maxY: high + span * 0.15,
        gridData: const FlGridData(show: true),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 48,
              getTitlesWidget: (value, meta) {
                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    _shortNumber(value),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 32,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();

                if (index < 0 || index >= keys.length) {
                  return const SizedBox.shrink();
                }

                return SideTitleWidget(
                  meta: meta,
                  child: Text(
                    _shortAccountName(keys[index], accounts),
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
        ),
        barGroups: [
          for (int i = 0; i < keys.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: result.accounts[keys[i]] ?? 0,
                  color: AccountConfig.colorOf(keys[i]),
                  width: 22,
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
        ],
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final code = keys[groupIndex];

              return BarTooltipItem(
                '${_accountName(code, accounts)}\n'
                '${_money.format(rod.toY)}',
                const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// Filter bulan dan tahun.
  Widget _buildPeriodFilter() {
    final currentYear = DateTime.now().year;

    final years = <int>{
      for (int year = currentYear - 5;
          year <= currentYear + 1;
          year++)
        year,
      _selectedYear,
    }.toList()
      ..sort((a, b) => b.compareTo(a));

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 8,
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_month),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Periode Laporan',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            DropdownButton<int>(
              value: _selectedMonth,
              underline: const SizedBox.shrink(),
              items: List.generate(12, (index) {
                return DropdownMenuItem<int>(
                  value: index + 1,
                  child: Text(_months[index]),
                );
              }),
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _selectedMonth = value;
                });
              },
            ),
            const SizedBox(width: 8),
            DropdownButton<int>(
              value: _selectedYear,
              underline: const SizedBox.shrink(),
              items: years.map((year) {
                return DropdownMenuItem<int>(
                  value: year,
                  child: Text(year.toString()),
                );
              }).toList(),
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _selectedYear = value;
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  /// Ringkasan pendapatan dan pengeluaran bulanan.
  Widget _buildMonthlySummary(Map<String, double> totals) {
    final income = totals['income'] ?? 0;
    final expense = totals['expense'] ?? 0;
    final balance = income - expense;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Ringkasan Bulanan',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Pemasukan',
                income,
                Colors.green,
              ),
            ),
            Expanded(
              child: _summaryCard(
                'Pengeluaran',
                expense,
                Colors.red,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Sisa Bulanan',
                balance,
                balance >= 0 ? Colors.teal : Colors.red,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Ringkasan arus kas pinjaman.
  Widget _buildLoanCashFlowSummary(
    Map<String, double> cashFlow,
  ) {
    final cashIn = cashFlow['cashIn'] ?? 0;
    final cashOut = cashFlow['cashOut'] ?? 0;
    final net = cashFlow['net'] ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Arus Kas Pinjaman',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        const Text(
          'Pergerakan uang dari pencairan dan pembayaran pinjaman. '
          'Tidak termasuk pendapatan atau pengeluaran rumah tangga.',
          style: TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Uang Masuk',
                cashIn,
                Colors.green,
              ),
            ),
            Expanded(
              child: _summaryCard(
                'Uang Keluar',
                cashOut,
                Colors.orange,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Arus Kas Bersih',
                net,
                net >= 0 ? Colors.teal : Colors.red,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Grafik perbandingan pendapatan dan pengeluaran.
  Widget _buildMonthlyComparison(Map<String, double> totals) {
    final income = totals['income'] ?? 0;
    final expense = totals['expense'] ?? 0;

    final maxValue = max(max(income, expense), 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Grafik Pemasukan dan Pengeluaran',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 210,
          child: BarChart(
            BarChartData(
              alignment: BarChartAlignment.spaceAround,
              maxY: maxValue * 1.25,
              minY: 0,
              gridData: const FlGridData(show: true),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                rightTitles: const AxisTitles(
                  sideTitles: SideTitles(showTitles: false),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    getTitlesWidget: (value, meta) {
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          _shortNumber(value),
                          style: const TextStyle(fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 32,
                    getTitlesWidget: (value, meta) {
                      String label;

                      if (value.toInt() == 0) {
                        label = 'Pemasukan';
                      } else if (value.toInt() == 1) {
                        label = 'Pengeluaran';
                      } else {
                        return const SizedBox.shrink();
                      }

                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          label,
                          style: const TextStyle(fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
              ),
              barGroups: [
                BarChartGroupData(
                  x: 0,
                  barRods: [
                    BarChartRodData(
                      toY: income,
                      color: Colors.green,
                      width: 38,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
                BarChartGroupData(
                  x: 1,
                  barRods: [
                    BarChartRodData(
                      toY: expense,
                      color: Colors.red,
                      width: 38,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ],
                ),
              ],
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final label = group.x == 0
                        ? 'Pemasukan'
                        : 'Pengeluaran';

                    return BarTooltipItem(
                      '$label\n${_money.format(rod.toY)}',
                      const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.circle, color: Colors.green, size: 10),
            SizedBox(width: 5),
            Text('Pemasukan'),
            SizedBox(width: 18),
            Icon(Icons.circle, color: Colors.red, size: 10),
            SizedBox(width: 5),
            Text('Pengeluaran'),
          ],
        ),
      ],
    );
  }

  /// Grafik pengeluaran berdasarkan kategori.
  Widget _buildCategoryChart(Map<String, double> categories) {
    final total = categories.values.fold<double>(
      0,
      (sum, value) => sum + value,
    );

    final colors = [
      Colors.blue,
      Colors.orange,
      Colors.green,
      Colors.purple,
      Colors.red,
      Colors.teal,
      Colors.pink,
      Colors.amber,
      Colors.indigo,
      Colors.cyan,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pengeluaran Berdasarkan Kategori',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        if (categories.isEmpty || total <= 0)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Center(
                child: Text(
                  'Belum ada pengeluaran pada periode ini.',
                ),
              ),
            ),
          )
        else ...[
          SizedBox(
            height: 220,
            child: PieChart(
              PieChartData(
                sectionsSpace: 3,
                centerSpaceRadius: 38,
                sections: [
                  for (int i = 0; i < categories.length; i++)
                    PieChartSectionData(
                      value: categories.values.elementAt(i),
                      color: colors[i % colors.length],
                      radius: 75,
                      title:
                          '${(categories.values.elementAt(i) / total * 100).toStringAsFixed(0)}%',
                      titleStyle: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (int i = 0; i < categories.length; i++)
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () {
                final selectedCategory =
                    categories.keys.elementAt(i);

                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TransactionHistoryPage(
                      initialMonth: _selectedMonth,
                      initialYear: _selectedYear,
                      category: selectedCategory,
                      type: 'expense',
                    ),
                  ),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: colors[i % colors.length],
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        categories.keys.elementAt(i),
                      ),
                    ),
                    Text(
                      _money.format(
                        categories.values.elementAt(i),
                      ),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Icon(
                      Icons.chevron_right,
                      size: 18,
                      color: Colors.grey,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }

  bool _isAccountInactive(
    String code,
    List<Map<String, dynamic>> accounts,
  ) {
    for (final account in accounts) {
      if (account['kode']?.toString() == code) {
        return account['is_active'] != true;
      }
    }

    return false;
  }

  /// Konten utama dashboard.
  Widget _buildContent(DashboardData data) {
    final result = data.result;
    final accounts = data.accounts;

    final monthlyTransactions = _getMonthlyTransactions(
      data.transactions,
    );

    final monthlyTotals = _getMonthlyTotals(
      monthlyTransactions,
    );

    final monthlyLoanCashFlow = _getMonthlyLoanCashFlow(
      monthlyTransactions,
    );

    final expenseCategories = _getExpenseCategories(
      monthlyTransactions,
    );

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        // ==========================================
        // 1. RINGKASAN KESELURUHAN
        // ==========================================
        Text(
          'Ringkasan Keseluruhan',
          style: Theme.of(context).textTheme.titleLarge,
        ),

        const SizedBox(height: 8),

        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Total Pendapatan',
                result.totalIncome,
                Colors.green,
              ),
            ),
            Expanded(
              child: _summaryCard(
                'Total Pengeluaran',
                result.totalExpense,
                Colors.red,
              ),
            ),
          ],
        ),

        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Surplus Rumah Tangga',
                result.balance,
                result.balance >= 0 ? Colors.teal : Colors.red,
              ),
            ),
            Expanded(
              child: _summaryCard(
                'Total Saldo Rekening',
                result.totalAssets,
                Colors.blue,
              ),
            ),
          ],
        ),

        // ==========================================
        // 2. ARUS KAS PINJAMAN KESELURUHAN
        // ==========================================
        const SizedBox(height: 12),

        Text(
          'Arus Kas Pinjaman Keseluruhan',
          style: Theme.of(context).textTheme.titleMedium,
        ),

        Row(
          children: [
            Expanded(
              child: _summaryCard(
                'Total Uang Masuk',
                result.loanCashIn,
                Colors.green,
              ),
            ),
            Expanded(
              child: _summaryCard(
                'Total Uang Keluar',
                result.loanCashOut,
                Colors.orange,
              ),
            ),
          ],
        ),

        // Peringatan jika rekonsiliasi saldo tidak sesuai.
        if (result.difference.abs() > 0.5)
          Card(
            color: Colors.orange.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  const Icon(
                    Icons.warning_amber,
                    color: Colors.orange,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Ada selisih ${_money.format(result.difference)} '
                      'antara perhitungan arus kas dan total saldo rekening. '
                      'Periksa transaksi, transfer, atau rekening yang digunakan.',
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 20),

        // ==========================================
        // 3. FILTER PERIODE
        // ==========================================
        _buildPeriodFilter(),

        const SizedBox(height: 12),

        // ==========================================
        // 4. RINGKASAN BULANAN
        // ==========================================
        _buildMonthlySummary(monthlyTotals),

        const SizedBox(height: 12),

        // ==========================================
        // 5. ARUS KAS PINJAMAN BULANAN
        // ==========================================
        _buildLoanCashFlowSummary(monthlyLoanCashFlow),

        // Jumlah transaksi pada periode terpilih.
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long,
                  color: Colors.blue,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Jumlah transaksi bulan ini'),
                ),
                Text(
                  monthlyTransactions.length.toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 8),

        // Membuka semua transaksi pada periode terpilih.
        OutlinedButton.icon(
          icon: const Icon(Icons.receipt_long),
          label: const Text('Lihat Semua Transaksi'),
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TransactionHistoryPage(
                  initialMonth: _selectedMonth,
                  initialYear: _selectedYear,
                ),
              ),
            );
          },
        ),

        const SizedBox(height: 16),

        // ==========================================
        // 6. GRAFIK PEMASUKAN DAN PENGELUARAN
        // ==========================================
        _buildMonthlyComparison(monthlyTotals),

        const SizedBox(height: 24),

        // ==========================================
        // 7. PENGELUARAN BERDASARKAN KATEGORI
        // ==========================================
        _buildCategoryChart(expenseCategories),

        const Divider(height: 36),

        // ==========================================
        // 8. SALDO SETIAP REKENING
        // ==========================================
        Text(
          'Saldo Setiap Rekening',
          style: Theme.of(context).textTheme.titleMedium,
        ),

        for (final entry in result.accounts.entries)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 4,
            ),
            leading: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: AccountConfig.colorOf(entry.key),
                shape: BoxShape.circle,
              ),
            ),
            title: Text(
              _accountName(entry.key, accounts),
            ),
            subtitle: _isAccountInactive(entry.key, accounts)
                ? const Text(
                    'Nonaktif',
                    style: TextStyle(color: Colors.grey),
                  )
                : null,
            trailing: Text(
              _money.format(entry.value),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: entry.value < 0 ? Colors.red : null,
              ),
            ),
          ),

        const SizedBox(height: 16),

        // ==========================================
        // 9. GRAFIK SALDO REKENING
        // ==========================================
        Text(
          'Grafik Saldo Rekening',
          style: Theme.of(context).textTheme.titleMedium,
        ),

        const SizedBox(height: 12),

        SizedBox(
          height: 240,
          child: _buildChart(result, accounts),
        ),
      ],
    );
  }

  /// Dialog informasi akun dan logout.
  Future<void> _showAccountDialog() async {
    final user = AuthService.currentUser;

    if (user == null) return;

    final householdFuture = HouseholdService.getMyHousehold();

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.account_circle, size: 28),
              SizedBox(width: 10),
              Text('Informasi Akun'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Email',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(user.email ?? '-'),
              const SizedBox(height: 16),
              const Text(
                'Rumah Tangga',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              FutureBuilder<Map<String, dynamic>?>(
                future: householdFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState ==
                      ConnectionState.waiting) {
                    return const LinearProgressIndicator();
                  }

                  if (snapshot.hasError) {
                    return const Text(
                      'Gagal mengambil informasi rumah tangga.',
                    );
                  }

                  final household = snapshot.data;

                  if (household == null) {
                    return const Text(
                      'Belum memiliki rumah tangga.',
                    );
                  }

                  final role = household['role'] == 'owner'
                      ? 'Owner'
                      : 'Member';

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(household['name']?.toString() ?? '-'),
                      const SizedBox(height: 4),
                      Text('Peran: $role'),
                    ],
                  );
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Tutup'),
            ),
            FilledButton.icon(
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              onPressed: () async {
                Navigator.pop(dialogContext);

                try {
                  await AuthService.signOut();
                } catch (error) {
                  if (!mounted) return;

                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Gagal logout: $error'),
                    ),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          // ==========================================
          // IKON NOTIFIKASI REALTIME
          // ==========================================
          StreamBuilder<List<Map<String, dynamic>>>(
            stream: _notificationsStream,
            builder: (context, snapshot) {
              final notifications = snapshot.data ?? [];

              final unreadCount =
                  NotificationService.countUnread(notifications);

              return IconButton(
                tooltip: 'Notifikasi',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const NotificationsPage(),
                    ),
                  );
                },
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.notifications_none),

                    if (unreadCount > 0)
                      Positioned(
                        right: -7,
                        top: -5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 17,
                            minHeight: 17,
                          ),
                          child: Text(
                            unreadCount > 99
                                ? '99+'
                                : unreadCount.toString(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),

          // ==========================================
          // INFORMASI AKUN DAN LOGOUT
          // ==========================================
          IconButton(
            tooltip: 'Akun dan Logout',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: _showAccountDialog,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<DashboardData>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(),
              );
            }

            if (snapshot.hasError) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  Text(
                    'Gagal mengambil data:\n${snapshot.error}',
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tarik ke bawah untuk mencoba lagi.',
                  ),
                ],
              );
            }

            if (!snapshot.hasData) {
              return const Center(
                child: Text('Data dashboard belum tersedia.'),
              );
            }

            return _buildContent(snapshot.data!);
          },
        ),
      ),
    );
  }
}
