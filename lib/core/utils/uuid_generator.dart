import 'package:uuid/uuid.dart';

class UuidGenerator {
  const UuidGenerator();

  static const _uuid = Uuid();

  String v4() => _uuid.v4();
}
