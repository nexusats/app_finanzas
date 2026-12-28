import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:app_finanzas/app/controller/account_provider.dart';
import 'package:app_finanzas/app/model/transaction.dart';
import 'package:app_finanzas/app/services/local/local_database.dart';
import 'package:app_finanzas/widgets/custom_snackbar.dart';

class TransactionsProvider extends ChangeNotifier {
  final List<Transaction> _transactions = [];
  Transaction? _selectedTransaction;
  bool _isLoading = true;
  Transaction? get selectedTransaction => _selectedTransaction;
  List<Transaction> get transactions => List.unmodifiable(_transactions);
  bool get isLoading => _isLoading;
  TransactionsProvider() {
    _loadLocal();
  }

  Future<void> _loadLocal() async {
    _isLoading = true;
    final stored = await LocalDatabase.getTransactions();
    _transactions
      ..clear()
      ..addAll(stored);
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchTransactionsIfNeeded({bool force = false}) => _loadLocal();
  Future<void> fetchTransactions({bool force = true}) => _loadLocal();
  Future<void> fetchTransactionById(int id) async {
    _selectedTransaction = _transactions.where((t) => t.id == id).firstOrNull;
    notifyListeners();
  }

  double getTotalSavings() => getTotalByType('saving');
  double getTotalIncomes() => getTotalByType('income');
  double getTotalExpenses() => getTotalByType('expense');
  double getTotalDebt() => getTotalByType('debt');
  double getBalance() => getTotalIncomes() - getTotalExpenses();
  double getTotalByType(String type) => _transactions
      .where((t) => t.type == type)
      .fold(0.0, (sum, t) => sum + t.amount);
  Map<String, double> getMonthlySummary([DateTime? month]) {
    final date = month ?? DateTime.now();
    final monthly = _transactions.where(
      (t) => t.date.year == date.year && t.date.month == date.month,
    );
    final income = monthly
        .where((t) => t.type == 'income')
        .fold(0.0, (s, t) => s + t.amount);
    final expense = monthly
        .where((t) => t.type == 'expense')
        .fold(0.0, (s, t) => s + t.amount);
    return {'income': income, 'expense': expense, 'balance': income - expense};
  }

  List<Transaction> getTransactionsByType(
    String type, {
    List<int> statusIds = const [8, 9],
  }) =>
      _transactions.where((t) => t.type == type).toList();

  Future<void> addTransaction(
    BuildContext context,
    Transaction transaction,
  ) async {
    final item = _copy(transaction, id: DateTime.now().microsecondsSinceEpoch);
    _transactions.add(item);
    await _persist(context);
    if (context.mounted) CustomSnackbar.show(context, 'Transacción guardada');
  }

  Future<void> updateTransaction(
    BuildContext context,
    Transaction updated,
  ) async {
    final index = _transactions.indexWhere((t) => t.id == updated.id);
    if (index < 0) return;
    _transactions[index] = updated;
    _selectedTransaction = updated;
    await _persist(context);
    if (context.mounted) {
      CustomSnackbar.show(context, 'Transacción actualizada');
    }
  }

  Future<void> removeTransaction(
    BuildContext context,
    Transaction transaction,
  ) async {
    _transactions.removeWhere((t) => t.id == transaction.id);
    if (_selectedTransaction?.id == transaction.id) _selectedTransaction = null;
    await _persist(context);
    if (context.mounted) CustomSnackbar.show(context, 'Transacción eliminada');
  }

  Future<void> _persist(BuildContext context) async {
    await LocalDatabase.saveTransactions(_transactions);
    await LocalDatabase.recalculateAccountBalances(_transactions);
    await context.read<AccountProvider>().refresh();
    notifyListeners();
  }

  Future<void> clearLocal() async {
    _transactions.clear();
    _selectedTransaction = null;
    await LocalDatabase.saveTransactions([]);
    await LocalDatabase.recalculateAccountBalances(const []);
    notifyListeners();
  }

  Transaction _copy(Transaction t, {int? id}) => Transaction(
        id: id ?? t.id,
        userId: t.userId,
        type: t.type,
        amount: t.amount,
        date: t.date,
        note: t.note,
        accountId: t.accountId,
        categoryId: t.categoryId,
        account: t.account,
        category: t.category,
        attachments: t.attachments,
      );
}
