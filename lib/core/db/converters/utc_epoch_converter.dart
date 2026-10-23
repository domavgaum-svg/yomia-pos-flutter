import 'package:drift/drift.dart';

class UtcEpochConverter extends TypeConverter<DateTime, int> {
  const UtcEpochConverter();

  @override
  DateTime fromSql(int fromDb) {
    return DateTime.fromMillisecondsSinceEpoch(fromDb, isUtc: true);
  }

  @override
  int toSql(DateTime value) {
    return value.toUtc().millisecondsSinceEpoch;
  }
}
