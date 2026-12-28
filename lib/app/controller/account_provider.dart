import 'package:flutter/material.dart';
import 'package:app_finanzas/app/model/account.dart';
import 'package:app_finanzas/app/services/local/local_database.dart';

class AccountProvider extends ChangeNotifier {
  final List<Account> _accounts = [];
  bool _isLoading = true;
  List<Account> get accounts => List.unmodifiable(_accounts);
  bool get isLoading => _isLoading;

  AccountProvider() {
    refresh();
  }

  Future<void> refresh() async {
    _isLoading = true;
    final saved = await LocalDatabase.getAccounts();
    _accounts
      ..clear()
      ..addAll(saved.where((a) => a.isArchived != true));
    _isLoading = false;
    notifyListeners();
  }

  Future<void> fetchIfNeeded({bool force = false}) => refresh();

  Future<bool> createAccount(Map<String, dynamic> data) async {
    final id = DateTime.now().microsecondsSinceEpoch;
    final amount = _amount(data['initial_balance']);
    final account = Account(
      id: id,
      name: (data['name'] ?? '').toString(),
      initialBalance: amount ?? 0,
      currentBalance: amount ?? 0,
      currentBalanceFormatted: (amount ?? 0).toStringAsFixed(2),
      isArchived: false,
    );
    await LocalDatabase.upsertAccount(account);
    await LocalDatabase.recalculateAccountBalances(
      await LocalDatabase.getTransactions(),
    );
    await refresh();
    return true;
  }

  Future<bool> updateAccount(int id, Map<String, dynamic> data) async {
    final index = _accounts.indexWhere((a) => a.id == id);
    if (index < 0) return false;
    final old = _accounts[index];
    final account = Account(
      id: id,
      userId: old.userId,
      name: (data['name'] ?? old.name).toString(),
      initialBalance: _amount(data['initial_balance']) ?? old.initialBalance,
      currentBalance: old.currentBalance,
      currentBalanceFormatted: old.currentBalanceFormatted,
      isArchived: data['is_archived'] as bool? ?? old.isArchived,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
    );
    await LocalDatabase.upsertAccount(account);
    await LocalDatabase.recalculateAccountBalances(
      await LocalDatabase.getTransactions(),
    );
    await refresh();
    return true;
  }

  Future<void> removeAccount(Account account) async {
    if (account.id != null) await LocalDatabase.removeAccount(account);
    await refresh();
  }

  Future<void> clear() async {
    _accounts.clear();
    await LocalDatabase.saveAccounts([]);
    notifyListeners();
  }

  Future<void> reload() => refresh();
  static double? _amount(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
}
