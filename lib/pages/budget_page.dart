
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/budget_model.dart';
import '../models/transaction_category_model.dart';
import '../services/budget_service.dart';
import '../services/household_service.dart';
import '../services/transaction_category_service.dart';

class BudgetPage extends StatefulWidget {
  const BudgetPage({super.key});

  @override
  State<BudgetPage> createState() => _BudgetPageState();
}

class _BudgetPageState extends State<BudgetPage> {
  DateTime _selectedPeriod = DateTime.now();

  List<BudgetModel> _budgets = [];

  bool _isLoading = true;
  bool _isOwner = false;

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
    _loadData();
  }

  // ===========================================================================
  // DATA
  // ===========================================================================

  Future<void> _loadData() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });
    }

    try {
      final household = await HouseholdService.getMyHousehold();

      if (household == null) {
        throw Exception('Rumah tangga tidak ditemukan.');
      }

      final role = household['role']?.toString();

      final budgets = await BudgetService.getBudgets(
        period: _selectedPeriod,
      );

      if (!mounted) return;

      setState(() {
        _isOwner = role == 'owner';
        _budgets = budgets;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  // ===========================================================================
  // FORMAT
  // ===========================================================================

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

  double get _totalBudget {
    return _budgets.fold(
      0,
      (total, item) => total + item.budgetAmount,
    );
  }

  double get _totalActual {
    return _budgets.fold(
      0,
      (total, item) => total + item.actualAmount,
    );
  }

  double get _totalRemaining {
    return _totalBudget - _totalActual;
  }

  // ===========================================================================
  // BUDGET WARNING STATUS
  // ===========================================================================

  // Menghitung jumlah kategori yang sudah mencapai batas peringatan.
  int get _warningCount {
    return _budgets.where(
      (budget) => budget.usagePercentage >= 80,
    ).length;
  }

  // Menghitung jumlah kategori yang sudah melebihi anggaran.
  int get _overBudgetCount {
    return _budgets.where(
      (budget) => budget.usagePercentage > 100,
    ).length;
  }

  // Warna status berdasarkan persentase penggunaan anggaran.
  Color _getBudgetStatusColor(double percentage) {
    if (percentage > 100) {
      return Theme.of(context).colorScheme.error;
    }

    if (percentage >= 100) {
      return Theme.of(context).colorScheme.error;
    }

    if (percentage >= 80) {
      return Colors.orange.shade800;
    }

    return Colors.green.shade700;
  }

  // Teks status berdasarkan persentase.
  String _getBudgetStatusText(double percentage) {
    if (percentage > 100) {
      return 'Melebihi Anggaran';
    }

    if (percentage >= 100) {
      return 'Anggaran Habis';
    }

    if (percentage >= 80) {
      return 'Mendekati Batas Anggaran';
    }

    return 'Anggaran Aman';
  }

  // Ikon status berdasarkan persentase.
  IconData _getBudgetStatusIcon(double percentage) {
    if (percentage >= 100) {
      return Icons.warning_amber_rounded;
    }

    if (percentage >= 80) {
      return Icons.notifications_active_outlined;
    }

    return Icons.check_circle_outline;
  }

  // ===========================================================================
  // MONTH NAVIGATION
  // ===========================================================================

  void _changeMonth(int difference) {
    setState(() {
      _selectedPeriod = DateTime(
        _selectedPeriod.year,
        _selectedPeriod.month + difference,
        1,
      );
    });

    _loadData();
  }

  // ===========================================================================
  // CREATE / EDIT BUDGET
  // ===========================================================================

  Future<void> _showBudgetForm({
    BudgetModel? budget,
  }) async {
    List<TransactionCategoryModel> categories;

    try {
      categories = await TransactionCategoryService.getCategories(
        type: 'expense',
        activeOnly: true,
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Gagal mengambil kategori: '
        '${e.toString().replaceFirst('Exception: ', '')}',
      );
      return;
    }

    if (!mounted) return;

    if (categories.isEmpty) {
      _showMessage(
        'Belum ada kategori pengeluaran aktif. '
        'Silakan tambahkan kategori terlebih dahulu.',
      );
      return;
    }

    final formKey = GlobalKey<FormState>();

    final amountController = TextEditingController(
      text: budget == null
          ? ''
          : budget.budgetAmount.round().toString(),
    );

    String? selectedCategoryId;

    if (budget != null &&
        categories.any((item) => item.id == budget.categoryId)) {
      selectedCategoryId = budget.categoryId;
    }

    bool isSaving = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                budget == null
                    ? 'Tambah Anggaran'
                    : 'Edit Anggaran',
              ),
              content: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Kategori Pengeluaran',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<String>(
                        initialValue: selectedCategoryId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: 'Pilih kategori',
                        ),
                        items: categories.map((category) {
                          return DropdownMenuItem<String>(
                            value: category.id,
                            child: Text(category.name),
                          );
                        }).toList(),
                        onChanged: isSaving
                            ? null
                            : (value) {
                                setDialogState(() {
                                  selectedCategoryId = value;
                                });
                              },
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Pilih kategori terlebih dahulu.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Nominal Anggaran',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextFormField(
                        controller: amountController,
                        enabled: !isSaving,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'[0-9.,]'),
                          ),
                        ],
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          prefixText: 'Rp ',
                          hintText: 'Contoh: 1500000',
                        ),
                        validator: (value) {
                          final amount = _parseAmount(value ?? '');

                          if (amount == null || amount <= 0) {
                            return 'Masukkan nominal yang valid.';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Periode: $_periodLabel',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (budget != null &&
                          selectedCategoryId == null) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Kategori sebelumnya sudah tidak aktif. '
                          'Silakan pilih kategori aktif yang baru.',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                FilledButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (!formKey.currentState!.validate()) {
                            return;
                          }

                          final amount = _parseAmount(
                            amountController.text,
                          );

                          if (amount == null) return;

                          setDialogState(() {
                            isSaving = true;
                          });

                          try {
                            if (budget == null) {
                              await BudgetService.createBudget(
                                categoryId: selectedCategoryId!,
                                period: _selectedPeriod,
                                amount: amount,
                              );
                            } else {
                              await BudgetService.updateBudget(
                                id: budget.id,
                                categoryId: selectedCategoryId!,
                                period: _selectedPeriod,
                                amount: amount,
                              );
                            }

                            if (!mounted || !dialogContext.mounted) return;

                            Navigator.pop(dialogContext);

                            _showMessage(
                              budget == null
                                  ? 'Anggaran berhasil ditambahkan.'
                                  : 'Anggaran berhasil diperbarui.',
                            );

                            await _loadData();
                          } catch (e) {
                            setDialogState(() {
                              isSaving = false;
                            });

                            if (!mounted) return;

                            _showMessage(
                              'Gagal menyimpan anggaran: '
                              '${e.toString().replaceFirst('Exception: ', '')}',
                            );
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Simpan'),
                ),
              ],
            );
          },
        );
      },
    );

    amountController.dispose();
  }

  double? _parseAmount(String value) {
    final normalized = value
        .trim()
        .replaceAll('.', '')
        .replaceAll(',', '.');

    return double.tryParse(normalized);
  }

  // ===========================================================================
  // DELETE BUDGET
  // ===========================================================================

  Future<void> _deleteBudget(BudgetModel budget) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Hapus Anggaran?'),
          content: Text(
            'Anggaran kategori "${budget.category}" '
            'akan dihapus untuk periode $_periodLabel.\n\n'
            'Riwayat transaksi tidak akan ikut terhapus.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
              ),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await BudgetService.deleteBudget(budget.id);

      if (!mounted) return;

      _showMessage('Anggaran berhasil dihapus.');

      await _loadData();
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Gagal menghapus anggaran: '
        '${e.toString().replaceFirst('Exception: ', '')}',
      );
    }
  }

  // ===========================================================================
  // MESSAGE
  // ===========================================================================

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // ===========================================================================
  // SUMMARY CARD
  // ===========================================================================

  Widget _buildSummaryCard() {
    final theme = Theme.of(context);

    final remainingColor = _totalRemaining < 0
        ? theme.colorScheme.error
        : theme.colorScheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Ringkasan Anggaran',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 18),
            _buildSummaryItem(
              label: 'Total Anggaran',
              amount: _totalBudget,
              icon: Icons.account_balance_wallet_outlined,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            _buildSummaryItem(
              label: 'Realisasi Pengeluaran',
              amount: _totalActual,
              icon: Icons.receipt_long_outlined,
              color: theme.colorScheme.tertiary,
            ),
            const Divider(height: 28),
            _buildSummaryItem(
              label: _totalRemaining < 0
                  ? 'Melebihi Anggaran'
                  : 'Sisa Anggaran',
              amount: _totalRemaining.abs(),
              icon: _totalRemaining < 0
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
            style: const TextStyle(fontSize: 13),
          ),
        ),
        Text(
          _formatCurrency(amount),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // OVERALL WARNING
  // ===========================================================================

  Widget _buildOverallWarning() {
    if (_warningCount == 0) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);

    final hasOverBudget = _overBudgetCount > 0;

    final warningColor = hasOverBudget
        ? theme.colorScheme.error
        : Colors.orange.shade800;

    final title = hasOverBudget
        ? 'Perhatian! Ada anggaran terlampaui.'
        : 'Beberapa anggaran mendekati batas.';

    final description = hasOverBudget
        ? '$_overBudgetCount kategori sudah melebihi batas anggaran.'
        : '$_warningCount kategori telah menggunakan minimal 80% '
            'dari anggarannya.';

    return Card(
      color: warningColor.withAlpha(20),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: warningColor,
              size: 26,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: warningColor,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // BUDGET STATUS LABEL
  // ===========================================================================

  Widget _buildBudgetStatus(double percentage) {
    final color = _getBudgetStatusColor(percentage);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withAlpha(22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            _getBudgetStatusIcon(percentage),
            size: 14,
            color: color,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              _getBudgetStatusText(percentage),
              style: TextStyle(
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // BUDGET ITEM
  // ===========================================================================

  Widget _buildBudgetItem(BudgetModel budget) {
    final theme = Theme.of(context);

    final percentage = budget.usagePercentage;

    final isOverBudget = percentage > 100;
    final isAtLimit = percentage >= 100;
    final isWarning = percentage >= 80;

    final progressColor = _getBudgetStatusColor(percentage);

    final progress = (percentage / 100).clamp(0.0, 1.0);

    final remaining = budget.remainingAmount;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    budget.category.isEmpty
                        ? 'Kategori tidak diketahui'
                        : budget.category,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ),
                if (_isOwner) ...[
                  IconButton(
                    tooltip: 'Edit anggaran',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _showBudgetForm(budget: budget);
                    },
                    icon: const Icon(Icons.edit_outlined),
                  ),
                  IconButton(
                    tooltip: 'Hapus anggaran',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      _deleteBudget(budget);
                    },
                    icon: Icon(
                      Icons.delete_outline,
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
              ],
            ),

            const SizedBox(height: 8),

            // Label status anggaran.
            _buildBudgetStatus(percentage),

            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Realisasi: ${_formatCurrency(budget.actualAmount)}',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  '${percentage.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: progressColor,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 9,
                backgroundColor:
                    theme.colorScheme.surfaceContainerHighest,
                valueColor: AlwaysStoppedAnimation<Color>(
                  progressColor,
                ),
              ),
            ),

            const SizedBox(height: 12),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Anggaran',
                  style: TextStyle(fontSize: 12),
                ),
                Text(
                  _formatCurrency(budget.budgetAmount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 5),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isOverBudget
                      ? 'Melebihi anggaran'
                      : isAtLimit
                          ? 'Sisa anggaran'
                          : 'Sisa anggaran',
                  style: TextStyle(
                    fontSize: 12,
                    color: isWarning
                        ? progressColor
                        : null,
                  ),
                ),
                Text(
                  _formatCurrency(remaining.abs()),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isWarning
                        ? progressColor
                        : theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // EMPTY STATE
  // ===========================================================================

  Widget _buildEmptyState() {
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: 45,
        horizontal: 20,
      ),
      child: Column(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 55,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 16),
          const Text(
            'Belum Ada Anggaran',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _isOwner
                ? 'Tambahkan anggaran untuk mulai mengontrol '
                    'pengeluaran rumah tangga.'
                : 'Owner belum membuat anggaran untuk periode ini.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          if (_isOwner) ...[
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _showBudgetForm(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Anggaran'),
            ),
          ],
        ],
      ),
    );
  }

  // ===========================================================================
  // BUILD
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Anggaran'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _isLoading ? null : _loadData,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),

      floatingActionButton: _isOwner && !_isLoading
          ? FloatingActionButton.extended(
              onPressed: () => _showBudgetForm(),
              icon: const Icon(Icons.add),
              label: const Text('Tambah Anggaran'),
            )
          : null,

      body: Column(
        children: [
          // Navigasi periode.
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
                                onPressed: _loadData,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Coba Lagi'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: _loadData,
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(
                            16,
                            8,
                            16,
                            100,
                          ),
                          children: [
                            _buildSummaryCard(),

                            // Peringatan keseluruhan.
                            if (_warningCount > 0) ...[
                              const SizedBox(height: 12),
                              _buildOverallWarning(),
                            ],

                            const SizedBox(height: 22),

                            Row(
                              children: [
                                const Expanded(
                                  child: Text(
                                    'Anggaran per Kategori',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${_budgets.length} kategori',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),

                            const SizedBox(height: 12),

                            if (_budgets.isEmpty)
                              _buildEmptyState()
                            else
                              ..._budgets.map(_buildBudgetItem),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}
