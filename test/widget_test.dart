import 'dart:io';

import 'package:app_finanzas/app/controller/transactions_provider.dart';
import 'package:app_finanzas/app/model/account.dart';
import 'package:app_finanzas/app/model/transaction.dart';
import 'package:app_finanzas/app/services/local/local_database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory directory;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('finanzas_test_');
    await LocalDatabase.init(path: directory.path);
  });

  tearDown(() async {
    await LocalDatabase.close();
    await directory.delete(recursive: true);
  });

  test('recalcula el saldo al crear, editar y eliminar movimientos', () async {
    final account = Account(
        id: 10, name: 'Efectivo', initialBalance: 100, currentBalance: 100);
    await LocalDatabase.upsertAccount(account);
    final transaction = Transaction(
        id: 1,
        type: 'income',
        amount: 50,
        date: DateTime.now(),
        accountId: 10,
        categoryId: 3);

    await LocalDatabase.saveTransactions([transaction]);
    await LocalDatabase.recalculateAccountBalances([transaction]);
    expect((await LocalDatabase.getAccounts()).single.currentBalance, 150);

    final edited = Transaction(
        id: 1,
        type: 'income',
        amount: 75,
        date: transaction.date,
        accountId: 10,
        categoryId: 3);
    await LocalDatabase.saveTransactions([edited]);
    await LocalDatabase.recalculateAccountBalances([edited]);
    expect((await LocalDatabase.getAccounts()).single.currentBalance, 175);

    await LocalDatabase.saveTransactions(const []);
    await LocalDatabase.recalculateAccountBalances(const []);
    expect((await LocalDatabase.getAccounts()).single.currentBalance, 100);
  });

  test('conserva cuentas y transacciones después de reabrir la base local',
      () async {
    await LocalDatabase.upsertAccount(
        Account(id: 20, name: 'Ahorros', initialBalance: 250));
    final transaction = Transaction(
        id: 2,
        type: 'expense',
        amount: 20,
        date: DateTime.now(),
        accountId: 20,
        categoryId: 4);
    await LocalDatabase.saveTransactions([transaction]);
    await LocalDatabase.close();
    await LocalDatabase.init(path: directory.path);

    expect((await LocalDatabase.getAccounts()).single.name, 'Ahorros');
    expect((await LocalDatabase.getTransactions()).single.amount, 20);
  });

  test('calcula el resumen mensual de ingresos, gastos y neto', () async {
    final date = DateTime.now();
    await LocalDatabase.saveTransactions([
      Transaction(
          id: 3,
          type: 'income',
          amount: 400,
          date: date,
          accountId: 20,
          categoryId: 5),
      Transaction(
          id: 4,
          type: 'expense',
          amount: 125,
          date: date,
          accountId: 20,
          categoryId: 6),
    ]);
    final provider = TransactionsProvider();
    await provider.fetchTransactionsIfNeeded(force: true);
    expect(provider.getMonthlySummary(),
        {'income': 400, 'expense': 125, 'balance': 275});
    provider.dispose();
  });
}
