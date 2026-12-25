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
  static const Set<String> validLoanTransactionRoles = {
    'debt_disbursement',
    'debt_payment',
    'debt_payment_reversal',
    'receivable_disbursement',
    'receivable_payment',
    'receivable_payment_reversal',
  };

  /// Menentukan tipe transaksi yang benar untuk setiap role pinjaman.
  static const Map<String, String> loanRoleTransactionTypes = {
    'debt_disbursement': 'income',
    'debt_payment': 'expense',
    'debt_payment_reversal': 'income',
    'receivable_disbursement': 'expense',
    'receivable_payment': 'income',
    'receivable_payment_reversal': 'expense',
  };
  bool get isLoanTransaction => loanId != null;

  // Memeriksa apakah transaksi memiliki role pinjaman.
  bool get hasLoanRole =>
      loanTransactionRole != null && loanTransactionRole!.trim().isNotEmpty;

  // Pemeriksaan apakah role transaksi termasuk role pinjaman yang dikenal.
  bool get hasValidLoanRole =>
      validLoanTransactionRoles.contains(loanTransactionRole);

  // Mengambil tipe transaksi yang seharusnya berdasarkan role.
  String? get expectedLoanTransactionType =>
      loanRoleTransactionTypes[loanTransactionRole];

  //  Memeriksa kesesuaian tipe transaksi dengan role.
  bool get hasValidLoanTransactionType => expectedLoanTransactionType == type.trim().toLowerCase();

  //Pemeriksaan apakah transaksi benar-benar transaksi pinjaman yang valid.
  bool get isValidLoanTransaction =>
      loanId != null && hasValidLoanRole && hasValidLoanTransactionType;

  factory TransactionModel.fromMap(Map<String, dynamic> map) {
    // Membaca nama kategori dari relasi tabel master.
    final categoryRelation = map['transaction_categories'];

    String masterCategoryName = '';

    if (categoryRelation is Map) {
      masterCategoryName = (categoryRelation['nama'] as String? ?? '').trim();
    }

    // Fallback untuk data yang belum mengambil relasi kategori.
    final storedCategory = (map['kategori'] as String? ?? '').trim();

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
      loanTransactionRole: map['loan_transaction_role']?.toString(),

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
