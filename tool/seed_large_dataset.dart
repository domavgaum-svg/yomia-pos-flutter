// ignore_for_file: avoid_print
import 'dart:io';

import 'package:drift/native.dart';
import 'package:kashir_pos/core/db/app_database.dart';
import 'package:kashir_pos/core/db/seed/database_seeder.dart';

void main(List<String> args) async {
  final stopwatch = Stopwatch()..start();

  var productsCount = 10000;
  var customersCount = 2000;
  var invoicesCount = 50000;
  String? dbPath;

  for (final arg in args) {
    if (arg.startsWith('--products=')) {
      productsCount = int.tryParse(arg.split('=')[1]) ?? productsCount;
    } else if (arg.startsWith('--customers=')) {
      customersCount = int.tryParse(arg.split('=')[1]) ?? customersCount;
    } else if (arg.startsWith('--invoices=')) {
      invoicesCount = int.tryParse(arg.split('=')[1]) ?? invoicesCount;
    } else if (arg.startsWith('--path=')) {
      dbPath = arg.split('=')[1];
    } else if (arg == '--quick') {
      productsCount = 500;
      customersCount = 100;
      invoicesCount = 1500;
    }
  }

  print('====================================================');
  print('  يومية / Yomia POS — أداة توليد البيانات الضخمة');
  print('====================================================');
  print('المستهدف: $productsCount منتج | $customersCount عميل | $invoicesCount فاتورة');

  final AppDatabase db;
  if (dbPath != null) {
    print('مسار قاعدة البيانات: $dbPath');
    final file = File(dbPath);
    if (!file.parent.existsSync()) {
      file.parent.createSync(recursive: true);
    }
    db = AppDatabase(NativeDatabase(file));
  } else {
    print('استخدام قاعدة بيانات تجريبية في الذاكرة (In-Memory)...');
    db = AppDatabase(NativeDatabase.memory());
  }

  final seeder = DatabaseSeeder(db);
  final options = SeedOptions(
    productsCount: productsCount,
    customersCount: customersCount,
    invoicesCount: invoicesCount,
    onProgress: (msg, pct) {
      const barWidth = 25;
      final filled = (pct * barWidth).round().clamp(0, barWidth);
      final bar = '[${'=' * filled}${' ' * (barWidth - filled)}]';
      final percentStr = (pct * 100).toStringAsFixed(1).padLeft(5);
      stdout.write('\r$bar $percentStr% $msg');
    },
  );

  try {
    await seeder.seed(options);
    print('\n----------------------------------------------------');
    print('اكتمل التوليد بنجاح في ${stopwatch.elapsed.inSeconds} ثانية!');

    // Print summary stats
    final pCount = await db.customSelect('SELECT COUNT(*) AS c FROM products').getSingle();
    final cCount = await db.customSelect('SELECT COUNT(*) AS c FROM customers').getSingle();
    final iCount = await db.customSelect('SELECT COUNT(*) AS c FROM invoices').getSingle();
    final itCount = await db.customSelect('SELECT COUNT(*) AS c FROM invoice_items').getSingle();
    final mCount = await db.customSelect('SELECT COUNT(*) AS c FROM stock_movements').getSingle();
    final lCount = await db.customSelect('SELECT COUNT(*) AS c FROM customer_ledger').getSingle();

    print('الإحصائيات النهائية في قاعدة البيانات:');
    print('  - المنتجات: ${pCount.read<int>('c')}');
    print('  - العملاء: ${cCount.read<int>('c')}');
    print('  - الفواتير: ${iCount.read<int>('c')}');
    print('  - بنود الفواتير: ${itCount.read<int>('c')}');
    print('  - حركات المخزون: ${mCount.read<int>('c')}');
    print('  - قيود دفتر العملاء: ${lCount.read<int>('c')}');
    print('====================================================');
  } finally {
    await db.close();
  }
}
