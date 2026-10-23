import 'package:uuid/uuid.dart';

class UuidGenerator {
  const UuidGenerator();

  static const _uuid = Uuid();

  static String generate() => _uuid.v4();

  String v4() => _uuid.v4();
}
