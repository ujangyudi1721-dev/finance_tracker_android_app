
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/account_config.dart';
import '../models/transaction_model.dart';
import '../services/transaction_service.dart';
import 'transaction_form_page.dart';
import '../widgets/error_dialog.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const int _limit = 200;

  late Future<List<TransactionModel>> _future;

  final NumberFormat _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _future = TransactionService.getTransactions(limit: _limit);
  }

  /// Memuat ulang data transaksi.
  Future<void> _refresh() async {
    final next = TransactionService.getTransactions(limit: _limit);

    setState(() {
      _future = next;
    });

    try {
      await next;
    } catch (_) {
      // Error ditampilkan melalui FutureBuilder.
    }
  }

  /// Membuka formulir tambah atau edit transaksi.
  Future<void> _openForm({TransactionModel? existing}) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => TransactionFormPage(existing: existing),
      ),
    );

    if (!mounted) return;

    await _refresh();
  }

  /// Menangani ketika transaksi ditekan.
  void _onTap(TransactionModel t) {
    if (t.type == 'transfer') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Transfer tidak bisa diubah. Hapus lalu buat lagi.',
          ),
        ),
      );
      return;
    }

    _openForm(existing: t);
  }

  /// Menampilkan konfirmasi sebelum menghapus transaksi.
  Future<void> _confirmDelete(TransactionModel t) async {
    final isTransfer = t.type == 'transfer';

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: Text(
          isTransfer
              ? 'Kedua sisi transfer (keluar dan masuk) akan dihapus.'
              : '"${t.note.isEmpty ? t.category : t.note}" akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    Object? error;

    try {
      if (isTransfer) {
        await TransactionService.deleteTransfer(t);
      } else {
        await TransactionService.deleteTransaction(t.id);
      }
    } catch (e) {
      error = e;
    }

    await _refresh();

    if (error != null && mounted) {
      await showErrorDialog(context, 'Gagal menghapus', error);
    }
  }

  /// Warna berdasarkan jenis transaksi.
  MaterialColor _colorOf(String type) {
    if (type == 'income') return Colors.green;
    if (type == 'expense') return Colors.red;
    return Colors.blue;
  }

  /// Ikon berdasarkan jenis transaksi.
  IconData _iconOf(String type) {
    if (type == 'income') return Icons.arrow_downward;
    if (type == 'expense') return Icons.arrow_upward;
    return Icons.swap_horiz;
  }

  /// Nama jenis transaksi untuk ditampilkan.
  String _typeLabel(String type) {
    switch (type) {
      case 'income':
        return 'Pemasukan';
      case 'expense':
        return 'Pengeluaran';
      case 'transfer':
        return 'Transfer';
      default:
        return 'Transaksi';
    }
  }

  /// Format jumlah transaksi.
  String _amountText(TransactionModel t) {
    if (t.type == 'income') {
      return '+${_money.format(t.amount)}';
    }

    if (t.type == 'expense') {
      return '-${_money.format(t.amount)}';
    }

    return t.amount >= 0
        ? '+${_money.format(t.amount)}'
        : _money.format(t.amount);
  }

  /// Menentukan judul transaksi.
  String _titleOf(TransactionModel t) {
    final note = t.note.trim();

    if (note.isNotEmpty) {
      return note;
    }

    return t.category.isNotEmpty
        ? t.category
        : 'Tanpa keterangan';
  }

  /// Menyusun informasi kategori, rekening, dan tanggal.
  Widget _subtitleOf(TransactionModel t) {
    final category = t.category.trim().isEmpty
        ? 'Tanpa kategori'
        : t.category.trim();

    final account = AccountConfig.nameOf(t.account);

    final date = DateFormat('d MMM y', 'id_ID').format(t.date);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_typeLabel(t.type)} • $category',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            const Icon(
              Icons.account_balance_wallet_outlined,
              size: 13,
              color: Colors.grey,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                account,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.grey,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          date,
          style: const TextStyle(
            fontSize: 12,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  /// Menampilkan identitas pembuat transaksi.
  Widget _buildCreatorInfo(TransactionModel t) {
    final creatorName = t.creatorName?.trim();

    // Transaksi lama yang belum memiliki identitas pembuat.
    if (creatorName == null || creatorName.isEmpty) {
      return const SizedBox.shrink();
    }

    final creatorRole = t.creatorRole?.trim();

    final roleLabel = creatorRole != null &&
            creatorRole.isNotEmpty
        ? ' (${creatorRole[0].toUpperCase()}'
            '${creatorRole.substring(1).toLowerCase()})'
        : '';

    return Padding(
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
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Finance Tracker'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<TransactionModel>>(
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

            final items = snapshot.data ?? [];

            if (items.isEmpty) {
              return ListView(
                children: const [
                  Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Belum ada transaksi.'),
                  ),
                ],
              );
            }

            return ListView.separated(
              padding: const EdgeInsets.only(bottom: 88),
              itemCount: items.length + 1,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return const Padding(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: Text(
                      'Tap = ubah, tekan lama = hapus',
                      style: TextStyle(
                        color: Colors.grey,
                        fontSize: 12,
                      ),
                    ),
                  );
                }

                final t = items[index - 1];
                final color = _colorOf(t.type);

                return ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: CircleAvatar(
                    backgroundColor: color.shade100,
                    child: Icon(
                      _iconOf(t.type),
                      color: color.shade700,
                    ),
                  ),
                  title: Text(
                    _titleOf(t),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _subtitleOf(t),
                      _buildCreatorInfo(t),
                    ],
                  ),
                  trailing: Text(
                    _amountText(t),
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: color.shade700,
                    ),
                  ),
                  onTap: () => _onTap(t),
                  onLongPress: () => _confirmDelete(t),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
