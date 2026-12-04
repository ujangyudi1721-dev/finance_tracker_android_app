
class TransactionModel {
  final dynamic id;
  final DateTime date;
  final String type;
  final String category;
  final String? categoryId;
  final double amount;
  final String account;
  final String note;

  // Identitas transaksi yang terhubung dengan pinjaman.
  final String? loanId;
  final String? loanTransactionRole;

  // Identitas pengguna yang pertama kali membuat transaksi.
  final String? createdBy;
  final String? creatorName;
  final String? creatorRole;

  const TransactionModel({
    required this.id,
    required this.date,
    required this.type,
    required this.category,
    this.categoryId,
    required this.amount,
    required this.account,
    required this.note,
    this.loanId,
    this.loanTransactionRole,
    this.createdBy,
    this.creatorName,
    this.creatorRole,
  });

  /// Menandai transaksi yang merupakan bagian dari arus kas pinjaman.
  bool get isLoanTransaction => loanId != null;

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    // Membaca nama kategori dari relasi tabel master.
    final categoryRelation = map['transaction_categories'];

    String masterCategoryName = '';

    if (categoryRelation is Map) {
      masterCategoryName =
          (categoryRelation['nama'] as String? ?? '').trim();
    }

    // Fallback untuk data yang belum mengambil relasi kategori.
    final storedCategory =
        (map['kategori'] as String? ?? '').trim();

    return TransactionModel(
      id: map['id'],
      date: DateTime.tryParse('${map['tanggal']}') ?? DateTime.now(),
      type: (map['tipe'] as String? ?? '').trim().toLowerCase(),
      category: masterCategoryName.isNotEmpty
          ? masterCategoryName
          : storedCategory,
      categoryId: map['category_id']?.toString(),
      amount: (map['jumlah'] as num?)?.toDouble() ?? 0,
      account: (map['akun'] as String? ?? '').trim().toLowerCase(),
      note: map['keterangan'] as String? ?? '',
      loanId: map['loan_id']?.toString(),
      loanTransactionRole:
          map['loan_transaction_role']?.toString(),

      // Identitas pembuat transaksi.
      createdBy: map['created_by']?.toString(),
      creatorName: map['creator_name']?.toString(),
      creatorRole: map['creator_role']?.toString(),
    );
  }

  Map<String, dynamic> toMap() => {
        'tanggal': date.toIso8601String().split('T').first,
        'tipe': type,
        'kategori': category,
        'category_id': categoryId,
        'jumlah': amount,
        'akun': account,
        'keterangan': note,
        'loan_id': loanId,
        'loan_transaction_role': loanTransactionRole,
      };
}
