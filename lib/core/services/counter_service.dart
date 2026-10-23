import 'package:drift/drift.dart';
import '../db/app_database.dart';

class CounterService {
  CounterService(this._db);

  final AppDatabase _db;

  /// Returns the next sequential integer for [name].
  ///
  /// This operation is atomic and gap-free. If an [executor] is provided
  /// (such as inside a [DatabaseConnectionUser.transaction]), any rollback
  /// will roll back the incremented counter value as well.
  Future<int> next(String name, [DatabaseConnectionUser? executor]) async {
    final exec = executor ?? _db;

    // Use RETURNING to fetch the incremented value atomically
    final updateResult = await exec.customSelect(
      'UPDATE counters SET value = value + 1 WHERE name = ? RETURNING value;',
      variables: [Variable.withString(name)],
    ).get();

    if (updateResult.isNotEmpty) {
      return updateResult.first.data.values.first as int;
    }

    // Row did not exist; insert initial value 1
    final insertResult = await exec.customSelect(
      'INSERT INTO counters (name, value) VALUES (?, 1) RETURNING value;',
      variables: [Variable.withString(name)],
    ).get();

    return insertResult.first.data.values.first as int;
  }

  /// Formats invoice sequence into human-readable number per docs/03 §6.
  /// Example: '000001' or 'INV-000001'
  String formatInvoiceNumber(int seq, {String prefix = ''}) {
    final padded = seq.toString().padLeft(6, '0');
    return prefix.isEmpty ? padded : '$prefix$padded';
  }

  /// Formats return sequence into human-readable number per docs/03 §7.
  /// Example: 'R-000001'
  String formatReturnNumber(int seq, {String prefix = 'R-'}) {
    final padded = seq.toString().padLeft(6, '0');
    return '$prefix$padded';
  }

  /// Formats stock receipt sequence into human-readable number.
  /// Example: 'REC-000001'
  String formatReceiptNumber(int seq, {String prefix = 'REC-'}) {
    final padded = seq.toString().padLeft(6, '0');
    return '$prefix$padded';
  }

  /// Formats stock count sequence into human-readable number.
  /// Example: 'CNT-000001'
  String formatCountNumber(int seq, {String prefix = 'CNT-'}) {
    final padded = seq.toString().padLeft(6, '0');
    return '$prefix$padded';
  }
}
