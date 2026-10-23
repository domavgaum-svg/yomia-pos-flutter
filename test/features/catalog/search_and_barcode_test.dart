import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/features/catalog/domain/services/barcode_normalizer.dart';
import 'package:kashir_pos/features/catalog/domain/services/ean_checksum.dart';
import 'package:kashir_pos/features/catalog/domain/services/internal_barcode_generator.dart';
import 'package:kashir_pos/features/catalog/domain/services/name_search_generator.dart';
import 'package:kashir_pos/features/catalog/domain/services/text_normalizer.dart';

void main() {
  group('Fixture F7 — Search & Barcode Normalization Tests', () {
    test('F7.1: normalize("أَحمد  شاي") -> "احمد شاي"', () {
      expect(TextNormalizer.normalize('أَحمد  شاي'), 'احمد شاي');
    });

    test('F7.2: Query "احمد" matches product "أحمد تي"', () {
      const product = 'أحمد تي';
      expect(TextNormalizer.matches(product, 'احمد'), isTrue);
      expect(TextNormalizer.matches(product, 'أحمد'), isTrue);
      expect(TextNormalizer.matches(product, 'تي'), isTrue);
      expect(TextNormalizer.matches(product, 'احمد تي'), isTrue);
      expect(TextNormalizer.matches(product, 'تي احمد'), isTrue); // order independent
      expect(TextNormalizer.matches(product, 'قهوة'), isFalse);
    });

    test('F7.3: "مياه معدنيه" matches "مياه معدنية"', () {
      const product = 'مياه معدنية';
      expect(TextNormalizer.matches(product, 'مياه معدنيه'), isTrue);
      expect(TextNormalizer.matches(product, 'معدنيه مياه'), isTrue);
      expect(TextNormalizer.normalize('مياه معدنية'), 'مياه معدنيه');
    });

    test('F7.4: Arabic-Indic digits in query convert: "٥٠٠ جرام" matches "500 جرام"', () {
      const product = 'جبنة بيضاء 500 جرام';
      expect(TextNormalizer.matches(product, '٥٠٠ جرام'), isTrue);
      expect(TextNormalizer.matches(product, '500'), isTrue);
      expect(TextNormalizer.matches(product, '٥٠٠'), isTrue);
      expect(TextNormalizer.normalize('٥٠٠ جرام'), '500 جرام');
    });

    test('F7.5: Barcode "0012345" keeps leading zeros through lookup', () {
      const barcode = '0012345';
      final normalized = BarcodeNormalizer.normalize(barcode);
      expect(normalized, '0012345');
      expect(normalized.length, 7);
      expect(normalized.startsWith('00'), isTrue);

      // Even with surrounding whitespace or tabs
      expect(BarcodeNormalizer.normalize('  0012345\t\n'), '0012345');

      // With Arabic digits
      expect(BarcodeNormalizer.normalize('٠٠١٢٣٤٥'), '0012345');
    });

    test('F7.6: Internal barcode generator returns 13 digits with valid EAN-13 check digit and prefix 2', () {
      const generator = InternalBarcodeGenerator();
      for (var i = 0; i < 50; i++) {
        final barcode = generator.generate();
        expect(barcode.length, 13, reason: 'Must be 13 digits');
        expect(barcode.startsWith('2'), isTrue, reason: 'Must start with prefix 2');
        expect(RegExp(r'^\d{13}$').hasMatch(barcode), isTrue, reason: 'Must be numeric');
        expect(EanChecksum.validateEan13(barcode), isTrue, reason: 'Must satisfy EAN-13 checksum');
        expect(InternalBarcodeGenerator.isInternalBarcode(barcode), isTrue);
      }
    });
  });

  group('TextNormalizer Detailed Edge Cases', () {
    test('Removes all Arabic diacritics and tatweel', () {
      // Fatha, Damma, Kasra, Shadda, Sukun, Tanween, Tatweel
      const withDiacritics = 'سُـكَّـرٌ نَـاعِـمٌ';
      expect(TextNormalizer.normalize(withDiacritics), 'سكر ناعم');
    });

    test('Unifies all forms of Alef (أ, إ, آ, ٱ -> ا)', () {
      expect(TextNormalizer.normalize('أرز'), 'ارز');
      expect(TextNormalizer.normalize('إبريق'), 'ابريق');
      expect(TextNormalizer.normalize('آيس كريم'), 'ايس كريم');
      expect(TextNormalizer.normalize('ٱبن'), 'ابن');
    });

    test('Unifies ى -> ي, ؤ -> و, ئ -> ي', () {
      expect(TextNormalizer.normalize('حلوى'), '浏览'.isEmpty ? 'حلوي' : 'حلوي');
      expect(TextNormalizer.normalize('مؤمن'), 'مومن');
      expect(TextNormalizer.normalize('فطائر'), 'فطاير');
    });

    test('Lowercases Latin letters and cleans multiple spaces', () {
      expect(
        TextNormalizer.normalize('  COCA-COLA   Zero   1L  '),
        'coca-cola zero 1l',
      );
    });

    test('NameSearchGenerator generates normalized string', () {
      expect(
        NameSearchGenerator.generate('أَحمد  شاي  ٥٠٠جم'),
        'احمد شاي 500جم',
      );
    });
  });

  group('BarcodeNormalizer Detailed Tests', () {
    test('Strips ASCII control characters', () {
      const barcodeWithControl = '\x02012345678905\x03\r\n';
      expect(BarcodeNormalizer.normalize(barcodeWithControl), '012345678905');
    });

    test('Preserves alphanumeric barcodes for Code128 / Code39', () {
      expect(BarcodeNormalizer.normalize('ABC-1234-XYZ'), 'ABC-1234-XYZ');
      expect(BarcodeNormalizer.isValidBarcode('ABC-1234-XYZ'), isTrue);
    });

    test('isValidBarcode checks length and characters', () {
      expect(BarcodeNormalizer.isValidBarcode('123'), isTrue);
      expect(BarcodeNormalizer.isValidBarcode('12'), isFalse); // too short
      expect(BarcodeNormalizer.isValidBarcode(''), isFalse);
      expect(BarcodeNormalizer.isValidBarcode('123 456'), isFalse); // space invalid
    });
  });

  group('EAN-13 and EAN-8 Checksum Tests', () {
    test('EAN-13 known valid barcodes pass validation', () {
      // 622300012345 + check digit:
      // 6*1 + 2*3 + 2*1 + 3*3 + 0*1 + 0*3 + 0*1 + 1*3 + 2*1 + 3*3 + 4*1 + 5*3
      // = 6 + 6 + 2 + 9 + 0 + 0 + 0 + 3 + 2 + 9 + 4 + 15 = 56 -> check digit = (10 - 6) % 10 = 4
      expect(EanChecksum.computeEan13CheckDigit('622300012345'), 4);
      expect(EanChecksum.validateEan13('6223000123454'), isTrue);

      // Wrong check digit fails
      expect(EanChecksum.validateEan13('6223000123455'), isFalse);
    });

    test('EAN-8 known valid barcodes pass validation', () {
      // 9638507 + check digit 4
      expect(EanChecksum.computeEan8CheckDigit('9638507'), 4);
      expect(EanChecksum.validateEan8('96385074'), isTrue);

      // Wrong check digit fails
      expect(EanChecksum.validateEan8('96385070'), isFalse);
    });

    test('Deterministic internal barcode from sequence', () {
      final code1 = InternalBarcodeGenerator.fromSequence(1);
      expect(code1.length, 13);
      expect(code1.startsWith('200000000001'), isTrue);
      expect(EanChecksum.validateEan13(code1), isTrue);

      final code100 = InternalBarcodeGenerator.fromSequence(100);
      expect(code100.length, 13);
      expect(code100.startsWith('200000000100'), isTrue);
      expect(EanChecksum.validateEan13(code100), isTrue);
    });
  });
}
