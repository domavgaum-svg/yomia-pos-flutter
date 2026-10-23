import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kashir_pos/app/theme/app_theme.dart';
import 'package:kashir_pos/core/settings/mode_presets.dart';
import 'package:kashir_pos/core/settings/settings_keys.dart';
import 'package:kashir_pos/core/widgets/brand_check.dart';
import 'package:kashir_pos/core/widgets/brand_lockup.dart';
import 'package:kashir_pos/core/widgets/brand_mark.dart';

void main() {
  group('Brand Identity (docs/12_BRAND_IDENTITY.md) Tests', () {
    test('Brand colors match exact hex values from docs/12 §3', () {
      expect(BrandColors.brandGreen, const Color(0xFF0B6B5C));
      expect(BrandColors.brandAmber, const Color(0xFFF5A623));
      expect(BrandColors.ink, const Color(0xFF14201D));
      expect(BrandColors.paper, const Color(0xFFF7F5EF));
      expect(BrandColors.card, const Color(0xFFFFFFFF));

      // Backward compatible aliases
      expect(AppColors.primary, BrandColors.brandGreen);
      expect(AppColors.background, BrandColors.paper);
      expect(AppColors.textPrimary, BrandColors.ink);
      expect(AppColors.textSecondary, BrandColors.onSurfaceVariant);
    });

    test('Brand presets include receiptBrandFooter defaulted to 1', () {
      expect(ModePresets.retailPreset[SettingsKeys.receiptBrandFooter], '1');
      expect(ModePresets.wholesalePreset[SettingsKeys.receiptBrandFooter], '1');
    });

    test('AppSemanticColors ThemeExtension works with copyWith and lerp', () {
      const semantic = AppSemanticColors.light;
      expect(semantic.success, BrandColors.success);
      expect(semantic.warning, BrandColors.warning);
      expect(semantic.info, BrandColors.info);

      final copy = semantic.copyWith(success: Colors.green);
      expect(copy.success, Colors.green);
      expect(copy.warning, BrandColors.warning);

      final lerped = semantic.lerp(copy, 0.5);
      expect(lerped.warning, BrandColors.warning);
    });

    testWidgets('BrandMark renders cleanly at 24, 96, and 512 dp without throwing', (tester) async {
      for (final size in [24.0, 96.0, 512.0]) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: BrandMark(size: size),
              ),
            ),
          ),
        );
        expect(find.byType(BrandMark), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('BrandMark supports inverted and mono modes', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                BrandMark(size: 48, inverted: true),
                BrandMark(size: 48, mono: true),
                BrandMark(size: 48, color: Colors.blue),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(BrandMark), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets('BrandLockup renders Arabic wordmark in RTL and Latin in LTR', (tester) async {
      // 1. RTL: Arabic wordmark «يومية»
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: BrandLockup(markSize: 48, showTagline: true),
            ),
          ),
        ),
      );
      expect(find.text('يومية'), findsOneWidget);
      expect(find.text('كل يوم تمام'), findsOneWidget);

      // 2. LTR: English wordmark «Yomia»
      await tester.pumpWidget(
        const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.ltr,
            child: Scaffold(
              body: BrandLockup(markSize: 48, showTagline: true),
            ),
          ),
        ),
      );
      expect(find.text('Yomia'), findsOneWidget);
      expect(find.text('Every day in order'), findsOneWidget);
    });

    testWidgets('BrandCheck animates and triggers onComplete', (tester) async {
      var completed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BrandCheck(
              size: 64,
              label: 'تمام',
              onComplete: () => completed = true,
            ),
          ),
        ),
      );

      expect(find.text('تمام'), findsOneWidget);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(completed, isTrue);
    });
  });
}
