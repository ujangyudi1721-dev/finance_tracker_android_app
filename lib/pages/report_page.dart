
import 'package:flutter/material.dart';

import '../models/monthly_report_model.dart';
import '../services/report_service.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({super.key});

  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  DateTime _selectedPeriod = DateTime.now();

  MonthlyReportModel? _report;

  bool _isLoading = true;
  String? _errorMessage;

  static const List<String> _monthNames = [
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
    _loadReport();
  }

  // =========================================================
  // DATA
  // =========================================================

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final result = await ReportService.getMonthlyReport(
        period: _selectedPeriod,
      );

      if (!mounted) return;

      setState(() {
        _report = result;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage =
            e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // =========================================================
  // FORMAT
  // =========================================================

  String _formatCurrency(double amount) {
    final value = amount.round().toString();

    final formatted = value.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => '.',
    );

    return 'Rp $formatted';
  }

  String get _periodLabel {
    return '${_monthNames[_selectedPeriod.month - 1]} '
        '${_selectedPeriod.year}';
  }

  String _shortMonth(DateTime date) {
    return _monthNames[date.month - 1].substring(0, 3);
  }

  // =========================================================
  // MONTH NAVIGATION
  // =========================================================

  void _changeMonth(int difference) {
    setState(() {
      _selectedPeriod = DateTime(
        _selectedPeriod.year,
        _selectedPeriod.month + difference,
        1,
      );
    });

    _loadReport();
  }

  // =========================================================
  // BUDGET WARNING
  // =========================================================

  Widget _buildBudgetWarning() {
    final report = _report!;
    final theme = Theme.of(context);

    // Kategori kebutuhan yang melewati anggaran.
    final overBudgetCategories = report.categories.where((item) {
      return item.isBudgeted &&
          item.actualAmount > item.budgetAmount;
    }).toList();

    // Total pembayaran cicilan melebihi anggaran.
    final loanOverBudget =
        report.totalLoanBudget > 0 &&
        report.loanActual > report.totalLoanBudget;

    // Tidak ada peringatan jika semuanya masih aman.
    if (overBudgetCategories.isEmpty && !loanOverBudget) {
      return const SizedBox.shrink();
    }

    final errorColor = theme.colorScheme.error;
    final backgroundColor = theme.colorScheme.errorContainer;
    final textColor = theme.colorScheme.onErrorContainer;

    return Card(
      color: backgroundColor,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: errorColor,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Peringatan Anggaran',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: textColor,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Text(
              'Ada anggaran yang telah melewati batas. '
              'Periksa rincian berikut:',
              style: TextStyle(
                fontSize: 12,
                color: textColor,
              ),
            ),

            const SizedBox(height: 12),

            // Peringatan kategori kebutuhan.
            ...overBudgetCategories.map((item) {
              final excess =
                  item.actualAmount - item.budgetAmount;

              final percentage = item.budgetAmount > 0
                  ? item.actualAmount /
                      item.budgetAmount *
                      100
                  : 0.0;

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: errorColor,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.categoryName,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Anggaran: '
                            '${_formatCurrency(item.budgetAmount)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Realisasi: '
                            '${_formatCurrency(item.actualAmount)}',
                            style: TextStyle(
                              fontSize: 11,
                              color: textColor,
                            ),
                          ),
                          Text(
                            'Melebihi: ${_formatCurrency(excess)} '
                            '(${percentage.toStringAsFixed(1)}%)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: errorColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),

            // Peringatan anggaran cicilan.
            if (loanOverBudget) ...[
              if (overBudgetCategories.isNotEmpty)
                Divider(color: textColor.withValues(alpha: 0.2)),

              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.error_outline,
                    color: errorColor,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Anggaran Cicilan Utang',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Anggaran: '
                          '${_formatCurrency(report.totalLoanBudget)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: textColor,
                          ),
                        ),
                        Text(
                          'Realisasi: '
                          '${_formatCurrency(report.loanActual)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: textColor,
                          ),
                        ),
                        Text(
                          'Melebihi: ${_formatCurrency(report.loanActual - report.totalLoanBudget)}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: errorColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  // =========================================================
  // SUMMARY
  // =========================================================

  Widget _buildSummaryCard() {
    final report = _report!;
    final theme = Theme.of(context);

    final remaining = report.remainingBudget;

    final remainingColor = remaining < 0
        ? theme.colorScheme.error
        : Colors.green.shade700;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ringkasan Keuangan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 18),

            _buildSummaryItem(
              label: 'Total Anggaran',
              amount: report.totalBudget,
              icon: Icons.account_balance_wallet_outlined,
              color: theme.colorScheme.primary,
            ),

            const SizedBox(height: 14),

            _buildSummaryItem(
              label: 'Anggaran Kebutuhan',
              amount: report.totalHouseholdBudget,
              icon: Icons.home_outlined,
              color: theme.colorScheme.primary,
            ),

            const SizedBox(height: 14),

            _buildSummaryItem(
              label: 'Anggaran Cicilan',
              amount: report.totalLoanBudget,
              icon: Icons.account_balance_outlined,
              color: Colors.orange.shade800,
            ),

            const Divider(height: 28),

            _buildSummaryItem(
              label: 'Total Pengeluaran',
              amount: report.totalActual,
              icon: Icons.receipt_long_outlined,
              color: theme.colorScheme.tertiary,
            ),

            const SizedBox(height: 14),

            _buildSummaryItem(
              label: 'Pengeluaran Kebutuhan',
              amount: report.householdActual,
              icon: Icons.shopping_basket_outlined,
              color: theme.colorScheme.primary,
            ),

            const SizedBox(height: 14),

            _buildSummaryItem(
              label: 'Pembayaran Cicilan Bersih',
              amount: report.loanActual,
              icon: Icons.payments_outlined,
              color: Colors.orange.shade800,
            ),

            const SizedBox(height: 14),

            _buildSummaryItem(
              label: 'Realisasi Kategori Beranggaran',
              amount: report.budgetedActual,
              icon: Icons.pie_chart_outline,
              color: Colors.orange.shade800,
            ),

            const Divider(height: 28),

            _buildSummaryItem(
              label: remaining < 0
                  ? 'Melebihi Anggaran'
                  : 'Sisa Anggaran',
              amount: remaining.abs(),
              icon: remaining < 0
                  ? Icons.warning_amber_rounded
                  : Icons.savings_outlined,
              color: remainingColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem({
    required String label,
    required double amount,
    required IconData icon,
    required Color color,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          color: color,
          size: 22,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 12),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          _formatCurrency(amount),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // BUDGET PROGRESS
  // =========================================================

  Widget _buildBudgetProgress() {
    final report = _report!;
    final theme = Theme.of(context);

    final percentage = report.usagePercentage;
    final progress = (percentage / 100).clamp(0.0, 1.0);

    final Color progressColor;

    if (percentage > 100) {
      progressColor = theme.colorScheme.error;
    } else if (percentage >= 80) {
      progressColor = Colors.orange.shade800;
    } else {
      progressColor = Colors.green.shade700;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Penggunaan Anggaran Kebutuhan',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),

            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${percentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: progressColor,
                  ),
                ),
                Text(
                  report.totalHouseholdBudget <= 0
                      ? 'Belum ada anggaran'
                      : percentage > 100
                          ? 'Melebihi batas'
                          : percentage >= 80
                              ? 'Mendekati batas'
                              : 'Dalam batas anggaran',
                  style: TextStyle(
                    color: progressColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor:
                    theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  progressColor,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Text(
              'Perhitungan ini hanya mencakup kategori kebutuhan '
              'yang sudah memiliki anggaran. Anggaran cicilan '
              'dihitung secara terpisah.',
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // LOAN BUDGET
  // =========================================================

  Widget _buildLoanBudgetSection() {
    final report = _report!;
    final theme = Theme.of(context);

    final loanBudgets = report.loanBudgets;
    final remaining = report.loanRemainingBudget;

    final remainingColor = remaining < 0
        ? theme.colorScheme.error
        : Colors.green.shade700;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.account_balance_outlined),
                SizedBox(width: 9),
                Expanded(
                  child: Text(
                    'Anggaran Cicilan Utang',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            _buildSummaryItem(
              label: 'Total Anggaran Cicilan',
              amount: report.totalLoanBudget,
              icon: Icons.event_note_outlined,
              color: theme.colorScheme.primary,
            ),

            const SizedBox(height: 13),

            _buildSummaryItem(
              label: 'Realisasi Pembayaran Bersih',
              amount: report.loanActual,
              icon: Icons.payments_outlined,
              color: Colors.orange.shade800,
            ),

            const SizedBox(height: 13),

            _buildSummaryItem(
              label: remaining < 0
                  ? 'Melebihi Anggaran Cicilan'
                  : 'Sisa Anggaran Cicilan',
              amount: remaining.abs(),
              icon: remaining < 0
                  ? Icons.warning_amber_rounded
                  : Icons.savings_outlined,
              color: remainingColor,
            ),

            const Divider(height: 28),

            const Text(
              'Rincian Per Pinjaman',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            if (loanBudgets.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    'Belum ada anggaran cicilan pada bulan ini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
              )
            else
              ...loanBudgets.map((item) {
                final statusLabel = item.isCancelled
                    ? 'Dibatalkan'
                    : item.isCompleted
                        ? 'Lunas'
                        : item.isActive
                            ? 'Aktif'
                            : 'Status tidak diketahui';

                final statusColor = item.isCancelled
                    ? theme.colorScheme.error
                    : item.isCompleted
                        ? Colors.green.shade700
                        : theme.colorScheme.primary;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.loanName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: statusColor,
                            ),
                          ),
                        ],
                      ),

                      if (item.relatedParty != null &&
                          item.relatedParty!.trim().isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Pihak terkait: ${item.relatedParty}',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],

                      const SizedBox(height: 9),

                      Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'Anggaran bulan ini',
                            style: TextStyle(fontSize: 11),
                          ),
                          Text(
                            _formatCurrency(item.budgetAmount),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),

                      if (item.isManualOverride) ...[
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            Icon(
                              Icons.edit_outlined,
                              size: 13,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Anggaran disesuaikan Owner',
                              style: TextStyle(
                                fontSize: 10,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              }),

            const SizedBox(height: 4),

            Text(
              'Realisasi pembayaran ditampilkan sebagai total '
              'seluruh pinjaman. Rincian realisasi per pinjaman '
              'belum dipisahkan.',
              style: TextStyle(
                fontSize: 10,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // LARGEST EXPENSE CATEGORIES
  // =========================================================

  Widget _buildLargestExpenses() {
    final report = _report!;
    final theme = Theme.of(context);

    final categories = report.largestExpenses
        .where((item) => item.actualAmount > 0)
        .take(5)
        .toList();

    if (categories.isEmpty) {
      return _buildEmptyCard(
        icon: Icons.receipt_long_outlined,
        message: 'Belum ada pengeluaran pada periode ini.',
      );
    }

    final maxAmount = categories.first.actualAmount;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Pengeluaran Terbesar',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 18),

            ...categories.asMap().entries.map((entry) {
              final index = entry.key;
              final item = entry.value;

              final percentage = report.totalActual <= 0
                  ? 0.0
                  : (item.actualAmount /
                          report.totalActual *
                          100)
                      .clamp(0.0, 100.0);

              final progress = maxAmount <= 0
                  ? 0.0
                  : (item.actualAmount / maxAmount)
                      .clamp(0.0, 1.0);

              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 25,
                          height: 25,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimaryContainer,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            item.categoryName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        Text(
                          _formatCurrency(item.actualAmount),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                        valueColor: AlwaysStoppedAnimation<Color>(
                          theme.colorScheme.primary,
                        ),
                      ),
                    ),

                    const SizedBox(height: 5),

                    Text(
                      '${percentage.toStringAsFixed(1)}% dari total pengeluaran'
                      '${item.isBudgeted ? '' : ' • Belum Dianggarkan'}',
                      style: TextStyle(
                        fontSize: 10,
                        color: item.isBudgeted
                            ? theme.colorScheme.onSurfaceVariant
                            : Colors.orange.shade800,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // CATEGORY BUDGET COMPARISON
  // =========================================================

  Widget _buildCategoryComparison() {
    final report = _report!;
    final theme = Theme.of(context);

    if (report.categories.isEmpty) {
      return _buildEmptyCard(
        icon: Icons.category_outlined,
        message: 'Belum ada data kategori untuk ditampilkan.',
      );
    }

    final categories = [...report.categories]
      ..sort((a, b) {
        final aTotal = a.actualAmount > a.budgetAmount
            ? a.actualAmount
            : a.budgetAmount;

        final bTotal = b.actualAmount > b.budgetAmount
            ? b.actualAmount
            : b.budgetAmount;

        return bTotal.compareTo(aTotal);
      });

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Anggaran vs Realisasi Kebutuhan',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                _buildLegend(
                  color: theme.colorScheme.primary,
                  label: 'Anggaran',
                ),
                const SizedBox(width: 18),
                _buildLegend(
                  color: Colors.orange.shade700,
                  label: 'Realisasi',
                ),
              ],
            ),

            const SizedBox(height: 18),

            ...categories.map((item) {
              final isOverBudget = item.isBudgeted &&
                  item.actualAmount > item.budgetAmount;

              final actualColor = isOverBudget
                  ? theme.colorScheme.error
                  : Colors.orange.shade700;

              final maxValue = item.budgetAmount > item.actualAmount
                  ? item.budgetAmount
                  : item.actualAmount;

              final budgetProgress = maxValue <= 0
                  ? 0.0
                  : item.budgetAmount / maxValue;

              final actualProgress = maxValue <= 0
                  ? 0.0
                  : item.actualAmount / maxValue;

              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.categoryName,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        if (isOverBudget)
                          Icon(
                            Icons.warning_amber_rounded,
                            color: theme.colorScheme.error,
                            size: 18,
                          ),
                      ],
                    ),

                    const SizedBox(height: 8),

                    _buildComparisonBar(
                      value: budgetProgress,
                      color: theme.colorScheme.primary,
                    ),

                    const SizedBox(height: 5),

                    _buildComparisonBar(
                      value: actualProgress,
                      color: actualColor,
                    ),

                    const SizedBox(height: 6),

                    Text(
                      item.isBudgeted
                          ? 'Anggaran ${_formatCurrency(item.budgetAmount)}'
                              ' • Realisasi ${_formatCurrency(item.actualAmount)}'
                              '${isOverBudget ? ' • MELEBIHI ${_formatCurrency(item.actualAmount - item.budgetAmount)}' : ''}'
                          : 'Belum dianggarkan • Realisasi '
                              '${_formatCurrency(item.actualAmount)}',
                      style: TextStyle(
                        fontSize: 10,
                        color: isOverBudget
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: isOverBudget
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildComparisonBar({
    required double value,
    required Color color,
  }) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: LinearProgressIndicator(
        value: value.clamp(0.0, 1.0),
        minHeight: 8,
        backgroundColor:
            Theme.of(context).colorScheme.surfaceContainerHighest,
        valueColor: AlwaysStoppedAnimation<Color>(color),
      ),
    );
  }

  Widget _buildLegend({
    required Color color,
    required String label,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 11),
        ),
      ],
    );
  }

  // =========================================================
  // SIX MONTH TREND
  // =========================================================

  Widget _buildMonthlyTrend() {
    final report = _report!;
    final theme = Theme.of(context);

    final trend = report.monthlyTrend;

    if (trend.isEmpty) {
      return _buildEmptyCard(
        icon: Icons.bar_chart,
        message: 'Belum ada riwayat bulanan.',
      );
    }

    double maxValue = 0;

    for (final item in trend) {
      if (item.totalExpense > maxValue) {
        maxValue = item.totalExpense;
      }

      if (item.totalBudget > maxValue) {
        maxValue = item.totalBudget;
      }
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tren Keuangan 6 Bulan',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),

            const SizedBox(height: 12),

            Row(
              children: [
                _buildLegend(
                  color: theme.colorScheme.primary,
                  label: 'Total Anggaran',
                ),
                const SizedBox(width: 18),
                _buildLegend(
                  color: Colors.orange.shade700,
                  label: 'Pengeluaran',
                ),
              ],
            ),

            const SizedBox(height: 22),

            SizedBox(
              height: 165,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: trend.map((item) {
                  final budgetHeight = maxValue <= 0
                      ? 0.0
                      : (item.totalBudget / maxValue) * 100;

                  final expenseHeight = maxValue <= 0
                      ? 0.0
                      : (item.totalExpense / maxValue) * 100;

                  final isSelected =
                      item.period.year == report.period.year &&
                      item.period.month == report.period.month;

                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Expanded(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      height: budgetHeight.clamp(2.0, 100.0),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                          top: Radius.circular(4),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      height: expenseHeight.clamp(2.0, 100.0),
                                      decoration: BoxDecoration(
                                        color: Colors.orange.shade700,
                                        borderRadius:
                                            const BorderRadius.vertical(
                                          top: Radius.circular(4),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _shortMonth(item.period),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: isSelected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            const Divider(),

            ...trend.map((item) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${_monthNames[item.period.month - 1]} '
                            '${item.period.year}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        Text(
                          _formatCurrency(item.totalExpense),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Anggaran: ${_formatCurrency(item.totalBudget)}',
                            style: TextStyle(
                              fontSize: 10,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                        Text(
                          'Cicilan: ${_formatCurrency(item.totalLoanExpense)}',
                          style: TextStyle(
                            fontSize: 10,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // EMPTY STATE
  // =========================================================

  Widget _buildEmptyCard({
    required IconData icon,
    required String message,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: 30,
          horizontal: 16,
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 38,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isLoading ? null : _loadReport,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      body: Column(
        children: [
          // Navigasi periode laporan.
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 8,
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _isLoading
                      ? null
                      : () => _changeMonth(-1),
                  icon: const Icon(Icons.chevron_left),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      _periodLabel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  onPressed: _isLoading
                      ? null
                      : () => _changeMonth(1),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : _errorMessage != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 45,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                _errorMessage!,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: _loadReport,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadReport,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            8,
                            16,
                            30,
                          ),
                          children: [
                            // PERINGATAN ANGGARAN
                            _buildBudgetWarning(),
                            const SizedBox(height: 12),

                            _buildSummaryCard(),
                            const SizedBox(height: 12),

                            _buildLoanBudgetSection(),
                            const SizedBox(height: 12),

                            _buildBudgetProgress(),
                            const SizedBox(height: 22),

                            const Text(
                              'Analisis Pengeluaran',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),

                            _buildLargestExpenses(),
                            const SizedBox(height: 12),

                            _buildCategoryComparison(),
                            const SizedBox(height: 22),

                            const Text(
                              'Riwayat Keuangan',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 10),

                            _buildMonthlyTrend(),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
