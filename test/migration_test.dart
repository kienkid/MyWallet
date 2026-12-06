import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_ledger/core/models.dart';
import 'package:pocket_ledger/data/app_database.dart';
import 'package:pocket_ledger/data/repositories.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('v1 database upgrades to v2 and keeps data', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('pl_mig');
    final path = '${dir.path}/test.db';

    final v1 = await AppDatabase.open(path: path, factory: databaseFactoryFfi, singleInstance: false, version: 1);
    await v1.insert('wallets', {
      'id': 'w1', 'name': 'Ví', 'icon_key': 'wallet', 'color_value': 1, 'currency_code': 'VND',
      'opening_balance': 1000, 'is_archived': 0, 'sort_order': 0, 'created_at': 0, 'updated_at': 0,
    });
    await v1.insert('transactions', {
      'id': 't1', 'type': 'expense', 'amount': 300, 'wallet_id': 'w1', 'category_id': 'exp_bills',
      'occurred_at': 0, 'note': 'Tiền điện', 'created_at': 0, 'updated_at': 0,
    });
    await v1.close();

    final v2 = await AppDatabase.open(path: path, factory: databaseFactoryFfi, singleInstance: false);
    expect(await v2.getVersion(), AppDatabase.schemaVersion);
    expect((await WalletRepository(v2).list()).single.balance, 700);
    final tx = (await v2.query('transactions')).single;
    expect(tx['note'], 'Tiền điện');
    expect(tx['to_wallet_id'], isNull);
    expect((await v2.query('categories', where: 'parent_id = ?', whereArgs: ['exp_bills'])).length, 6);
    expect(await v2.query('people'), isEmpty);
    await v2.close();
    await dir.delete(recursive: true);
  });

  test('v2 database upgrades to v3: custom categories kept, missing defaults added', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('pl_mig3');
    final path = '${dir.path}/test.db';

    final v2 = await AppDatabase.open(path: path, factory: databaseFactoryFfi, singleInstance: false, version: 2);
    // Simulate an install created before the 4 extra defaults existed.
    await v2.delete('categories',
        where: "id IN ('exp_family','exp_donations','exp_relationship','inc_sale')");
    final cats = CategoryRepository(v2);
    final top = await cats.create(type: TxType.expense, name: 'Thú cưng', iconKey: 'pets', colorValue: 1);
    final sub = await cats.create(
        type: TxType.expense, name: 'Phí rác', iconKey: 'receipt', colorValue: 2, parentId: 'exp_bills');
    // A user category with the same name as a default must not block the upgrade.
    await cats.create(type: TxType.income, name: 'Sale', iconKey: 'cash', colorValue: 3);
    await v2.update('categories', {'name': 'Ăn uống gia đình', 'name_key': null},
        where: 'id = ?', whereArgs: ['exp_food']); // user-renamed default
    final before = await v2.query('categories', orderBy: 'id');
    await v2.close();

    final v3 = await AppDatabase.open(path: path, factory: databaseFactoryFfi, singleInstance: false);
    expect(await v3.getVersion(), 3);
    final after = {for (final r in await v3.query('categories')) r['id']! as String: r};
    // Nothing that existed before was changed.
    for (final r in before) {
      expect(after[r['id']], r, reason: 'category ${r['id']} changed');
    }
    expect(after[top.id]!['name'], 'Thú cưng');
    expect(after[sub.id]!['parent_id'], 'exp_bills');
    expect(after['exp_food']!['name'], 'Ăn uống gia đình');
    // Missing defaults were added (Sale skipped: the user already has one).
    expect(after.keys, containsAll(['exp_family', 'exp_donations', 'exp_relationship']));
    expect(after.containsKey('inc_sale'), isFalse);
    expect(after.length, before.length + 3);
    await v3.close();
    await dir.delete(recursive: true);
  });

  test('upgrade is a no-op when the defaults already exist', () async {
    sqfliteFfiInit();
    final dir = await Directory.systemTemp.createTemp('pl_mig3b');
    final path = '${dir.path}/test.db';
    final v2 = await AppDatabase.open(path: path, factory: databaseFactoryFfi, singleInstance: false, version: 2);
    await CategoryRepository(v2).create(type: TxType.expense, name: 'Cafe sáng', iconKey: 'local_cafe', colorValue: 1);
    final before = await v2.query('categories', orderBy: 'id');
    await v2.close();
    final v3 = await AppDatabase.open(path: path, factory: databaseFactoryFfi, singleInstance: false);
    expect(await v3.query('categories', orderBy: 'id'), before);
    await v3.close();
    await dir.delete(recursive: true);
  });
}
