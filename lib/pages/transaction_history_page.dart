import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/transaction_model.dart';
import '../services/transaction_service.dart';

class TransactionHistoryPage extends StatefulWidget {
  final int? initialMonth;
  final int? initialYear;
  final String? category;
  final String? type;

  const TransactionHistoryPage({
    super.key,
    this.initialMonth,
    this.initialYear,
    this.category,
    this.type,
  });

  @override
  State<TransactionHistoryPage> createState() => _TransactionHistoryPageState();
}

class _TransactionHistoryPageState extends State<TransactionHistoryPage> {
  late int _selectedMonth;
  late int _selectedYear;

  // Filter rentang tanggal.
  DateTime? _startDate;
  DateTime? _endDate;

  late Future<List<TransactionModel>> _future;

  final NumberFormat _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final DateFormat _dateFormat = DateFormat('dd MMM yyyy', 'id_ID');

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

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _selectedMonth = widget.initialMonth ?? now.month;
    _selectedYear = widget.initialYear ?? now.year;

    _future = _loadTransactions();
  }

  /// Mengambil seluruh transaksi rumah tangga.
  Future<List<TransactionModel>> _loadTransactions() {
    return TransactionService.getAllTransactions();
  }

  /// Memuat ulang transaksi.
  Future<void> _refresh() async {
    final next = _loadTransactions();

    setState(() {
      _future = next;
    });

    try {
      await next;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  // Memilih tanggal mulai.
  Future<void> _selectStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _startDate = selected;

      // Jika tanggal akhir lebih awal,
      // Sesuaikan dengan tanggal mulai.
      if (_endDate != null && _endDate!.isBefore(_startDate!)) {
        _endDate = _startDate;
      }
    });
  }

  // Memilih tanggal akhir.
  Future<void> _selectEndDate() async {
    final firstAllowedDate = _startDate ?? DateTime(2000);

    final initialDate = _endDate != null && !_endDate!.isBefore(firstAllowedDate)
        ? _endDate!
        : firstAllowedDate;

    final selected = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstAllowedDate,
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _endDate = selected;
    });
  }

  /// Memfilter transaksi berdasarkan periode,
  /// kategori, dan jenis transaksi.
  List<TransactionModel> _filterTransactions(
    List<TransactionModel> transactions,
  ) {
    final result = transactions.where((transaction) {
      final matchesPeriod =
          _startDate == null && _endDate == null 
            ? transaction.date.year == _selectedYear && 
                transaction.date.month == _selectedMonth
               : (_startDate == null || 
                !transaction.date.isBefore(_startDate!)) && 
                  (_endDate == null ||
                      transaction.date.isBefore(
                        _endDate!.add(const Duration(days: 1)),
                        ));

      final transactionCategory = transaction.category.trim().toLowerCase();

      final selectedCategory = widget.category?.trim().toLowerCase();

      final transactionType = transaction.type.trim().toLowerCase();

      final selectedType = widget.type?.trim().toLowerCase();

      final matchesCategory =
          selectedCategory == null || transactionCategory == selectedCategory;

      final matchesType =
          selectedType == null || transactionType == selectedType;

      return matchesPeriod && matchesCategory && matchesType;
    }).toList();

    result.sort((a, b) => b.date.compareTo(a.date));
    return result;
  }

  /// Menghitung total berdasarkan jenis transaksi.
  Map<String, double> _calculateTotals(List<TransactionModel> transactions) {
    double income = 0;
    double expense = 0;
    double transfer = 0;

    for (final transaction in transactions) {
      // Transaksi pinjaman tidak masuk ringkasan biasa.
      if (transaction.isLoanTransaction || transaction.hasLoanRole) {
        continue;
      }

      final type = transaction.type.trim().toLowerCase();

      // Nominal income dan expense harus positif dan finite.
      if (type != 'transfer' &&
          (!transaction.amount.isFinite || transaction.amount <= 0)) {
        continue;
      }
      switch (type) {
        case 'income':
          income += transaction.amount;
          break;
        case 'expense':
          expense += transaction.amount;
          break;
        case 'transfer':
          transfer += transaction.amount.abs();
          break;
      }
    }

    return {'income': income, 'expense': expense, 'transfer': transfer};
  }

  /// Filter periode.
  Widget _buildPeriodFilter() {
    final currentYear = DateTime.now().year;

    final years = <int>{
      for (int year = currentYear - 5; year <= currentYear + 1; year++) year,
      _selectedYear,
    }.toList()..sort((a, b) => b.compareTo(a));

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.calendar_month),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Periode',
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

/// Filter rentang tanggal.
Widget _buildDateRangeFilter() {
  return Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Filter Rentang Tanggal',
            style: TextStyle(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          // Tombol tanggal mulai.
          OutlinedButton.icon(
            onPressed: _selectStartDate,
            icon: const Icon(Icons.calendar_today),
            label: Text(
              _startDate == null
                  ? 'Tanggal Mulai'
                  : _dateFormat.format(_startDate!),
            ),
          ),

          // Tombol tanggal akhir.
          OutlinedButton.icon(
            onPressed: _selectEndDate,
            icon: const Icon(Icons.event),
            label: Text(
              _endDate == null
                  ? 'Tanggal Akhir'
                  : _dateFormat.format(_endDate!),
            ),
          ),

          const SizedBox(height: 8),
          // Tombol reset filter.
          if (_startDate != null || _endDate != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  setState(() {
                    _startDate = null;
                    _endDate = null;
                  });
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Reset Filter'),
              ),
            ),
        ],

      ),
    ),
  );
}

  /// Ringkasan transaksi.
  Widget _buildSummary(List<TransactionModel> transactions) {
    final totals = _calculateTotals(transactions);

    final income = totals['income'] ?? 0;
    final expense = totals['expense'] ?? 0;
    final transfer = totals['transfer'] ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: _summaryItem('Pemasukan', income, Colors.green),
                ),
                Expanded(
                  child: _summaryItem('Pengeluaran', expense, Colors.red),
                ),
              ],
            ),

            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: _summaryItem('Total Transfer', transfer, Colors.blue),
                ),
              ],
            ),

            const Divider(height: 24),
            Row(
              children: [
                const Expanded(child: Text('Jumlah transaksi')),
                Text(
                  transactions.length.toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryItem(String title, double amount, Color color) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(color: color, fontSize: 12)),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            _money.format(amount),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ),
      ],
    );
  }

  /// Judul halaman sesuai filter.
  String _pageTitle() {
    if (widget.category != null) {
      return 'Transaksi ${widget.category}';
    }

    return 'Riwayat Transaksi';
  }

  /// Tampilan satu transaksi.
  Widget _buildTransactionTile(TransactionModel transaction) {
    final isIncome = transaction.type == 'income';
    final isExpense = transaction.type == 'expense';
    final isTransfer = transaction.type == 'transfer';

    final color = isIncome
        ? Colors.green
        : isExpense
        ? Colors.red
        : Colors.blue;

    final icon = isIncome
        ? Icons.arrow_downward
        : isExpense
        ? Icons.arrow_upward
        : Icons.swap_horiz;

    final typeLabel = isIncome
        ? 'Pemasukan'
        : isExpense
        ? 'Pengeluaran'
        : isTransfer
        ? 'Transfer'
        : transaction.type;

    final title = transaction.note.trim().isNotEmpty
        ? transaction.note
        : transaction.category.isNotEmpty
        ? transaction.category
        : 'Transaksi';

    final prefix = isIncome
        ? '+ '
        : isExpense
        ? '- '
        : '';

    // Format nama peran Owner / Member.
    final creatorRole = transaction.creatorRole?.trim();

    final roleLabel = creatorRole != null && creatorRole.isNotEmpty
        ? ' (${creatorRole[0].toUpperCase()}'
              '${creatorRole.substring(1).toLowerCase()})'
        : '';

    final creatorName = transaction.creatorName?.trim();

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(icon, color: color),
        ),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$typeLabel • ${_dateFormat.format(transaction.date)}'),
            if (transaction.category.isNotEmpty)
              Text(
                'Kategori: ${transaction.category}',
                style: const TextStyle(fontSize: 12),
              ),
            Text(
              'Akun: ${transaction.account}',
              style: const TextStyle(fontSize: 12),
            ),

            // Identitas pengguna yang pertama kali menginput.
            if (creatorName != null && creatorName.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.person_outline,
                      size: 14,
                      color: Colors.grey,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        'Diinput oleh: $creatorName$roleLabel',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
        trailing: Text(
          '$prefix${_money.format(transaction.amount)}',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  /// Isi halaman riwayat transaksi.
  Widget _buildContent(List<TransactionModel> allTransactions) {
    final transactions = _filterTransactions(allTransactions);

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        _buildPeriodFilter(),
        _buildDateRangeFilter(),

        if (widget.category != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Chip(
              avatar: const Icon(Icons.category, size: 18),
              label: Text(widget.category!),
              onDeleted: () {
                Navigator.pop(context);
              },
            ),
          ),

        _buildSummary(transactions),

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: Text(
                'Daftar Transaksi',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            Text(
              '${transactions.length} transaksi',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),

        const SizedBox(height: 8),

        if (transactions.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(Icons.receipt_long, size: 42, color: Colors.grey),
                  SizedBox(height: 12),
                  Text(
                    'Belum ada transaksi pada periode ini.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          for (final transaction in transactions)
            _buildTransactionTile(transaction),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_pageTitle())),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<TransactionModel>>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 42),
                  const SizedBox(height: 12),
                  Text(
                    'Gagal mengambil transaksi:\n${snapshot.error}',
                    style: const TextStyle(color: Colors.red),
                  ),
                  const SizedBox(height: 12),
                  const Text('Tarik ke bawah untuk mencoba lagi.'),
                ],
              );
            }

            if (!snapshot.hasData) {
              return const Center(
                child: Text('Data transaksi tidak tersedia.'),
              );
            }

            return _buildContent(snapshot.data!);
          },
        ),
      ),
    );
  }
}
