import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/theme/brand_tokens.dart';
import '../../../core/feedback/scan_feedback.dart';
import '../../../core/quantity/qty.dart';
import '../../../core/settings/settings_keys.dart';
import '../../../core/settings/settings_providers.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/money_text.dart';
import '../../catalog/data/catalog_providers.dart';
import '../../catalog/domain/models/barcode_models.dart';
import '../../catalog/presentation/widgets/barcode_scanner_widget.dart';
import '../../catalog/presentation/widgets/hardware_scanner_listener.dart';
import '../../catalog/presentation/widgets/product_form_sheet.dart';

enum ScanSource { camera, hardware, manual }

class ScannedItemEntry {
  const ScannedItemEntry({
    required this.timestamp,
    required this.source,
    required this.result,
  });

  final DateTime timestamp;
  final ScanSource source;
  final BarcodeLookupResult result;
}

class ScanTestScreen extends ConsumerStatefulWidget {
  const ScanTestScreen({super.key});

  @override
  ConsumerState<ScanTestScreen> createState() => _ScanTestScreenState();
}

class _ScanTestScreenState extends ConsumerState<ScanTestScreen> {
  final List<ScannedItemEntry> _history = [];
  bool _isCameraActive = true;
  final TextEditingController _manualInputController = TextEditingController();

  @override
  void dispose() {
    _manualInputController.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(String rawBarcode, ScanSource source) async {
    final barcodeService = ref.read(barcodeServiceProvider);
    final feedback = ref.read(scanFeedbackProvider);

    final result = await barcodeService.lookup(rawBarcode);

    if (result.isFound) {
      await feedback.playSuccess();
    } else {
      await feedback.playError();
    }

    if (mounted) {
      setState(() {
        _history.insert(
          0,
          ScannedItemEntry(
            timestamp: DateTime.now(),
            source: source,
            result: result,
          ),
        );
      });
    }
  }

  void _onManualSubmit() {
    final text = _manualInputController.text.trim();
    if (text.isEmpty) return;
    _manualInputController.clear();
    _handleBarcode(text, ScanSource.manual);
  }

  @override
  Widget build(BuildContext context) {
    final settingsRepo = ref.watch(settingsRepositoryProvider);
    final isSoundOn = settingsRepo.getBool(SettingsKeys.scanSound, defaultValue: true);

    return HardwareScannerListener(
      onBarcodeScanned: (code) => _handleBarcode(code, ScanSource.hardware),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('اختبار قارئ الباركود'),
          actions: [
            // Sound toggle
            IconButton(
              tooltip: isSoundOn ? 'صوت المسح مفعل' : 'صوت المسح مكتوم',
              icon: Icon(isSoundOn ? Icons.volume_up : Icons.volume_off),
              onPressed: () async {
                await settingsRepo.setBool(SettingsKeys.scanSound, !isSoundOn);
                ref.invalidate(settingsStreamProvider);
              },
            ),
            // Camera toggle
            IconButton(
              tooltip: _isCameraActive ? 'إيقاف الكاميرا' : 'تشغيل الكاميرا',
              icon: Icon(_isCameraActive ? Icons.videocam : Icons.videocam_off),
              onPressed: () {
                setState(() => _isCameraActive = !_isCameraActive);
              },
            ),
            // Clear history
            if (_history.isNotEmpty)
              IconButton(
                tooltip: 'مسح السجل',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => setState(() => _history.clear()),
              ),
          ],
        ),
        body: Column(
          children: [
            // Camera Viewfinder Section
            if (_isCameraActive)
              Container(
                height: 240,
                width: double.infinity,
                color: Colors.black,
                child: BarcodeScannerWidget(
                  onBarcodeScanned: (code) => _handleBarcode(code, ScanSource.camera),
                  onManualEntryPressed: () {
                    setState(() => _isCameraActive = false);
                  },
                ),
              )
            else
              Container(
                height: 64,
                width: double.infinity,
                color: BrandColors.surface,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Icon(Icons.videocam_off_outlined, color: BrandColors.onSurfaceVariant),
                    const SizedBox(width: 8),
                    const Text('الكاميرا متوقفة لتوفير البطارية'),
                    const Spacer(),
                    TextButton.icon(
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('تشغيل'),
                      onPressed: () => setState(() => _isCameraActive = true),
                    ),
                  ],
                ),
              ),

            // Hardware Scanner / Manual Input Info Bar
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              color: BrandColors.card,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _manualInputController,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        hintText: 'أدخل الباركود يدوياً أو بالسكانر...',
                        prefixIcon: const Icon(Icons.keyboard_outlined),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: _onManualSubmit,
                        ),
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(BrandRadii.input),
                          borderSide: const BorderSide(color: BrandColors.outlineVariant),
                        ),
                      ),
                      onSubmitted: (_) => _onManualSubmit(),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Scanned History List
            Expanded(
              child: _history.isEmpty
                  ? const EmptyState(
                      title: 'جاهز للمسح',
                      description: 'وجّه الكاميرا نحو باركود أي منتج، أو استخدم قارئ الباركود الخارجي.',
                      icon: Icons.qr_code_scanner,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: _history.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final item = _history[index];
                        return _ScannedResultCard(
                          entry: item,
                          onQuickAdd: (rawCode) {
                            ProductFormSheet.show(
                              context,
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScannedResultCard extends StatelessWidget {
  const _ScannedResultCard({
    required this.entry,
    required this.onQuickAdd,
  });

  final ScannedItemEntry entry;
  final ValueChanged<String> onQuickAdd;

  String _formatSource(ScanSource source) {
    switch (source) {
      case ScanSource.camera:
        return '📷 كاميرا';
      case ScanSource.hardware:
        return '⌨️ قارئ خارجي';
      case ScanSource.manual:
        return '✍️ يدوي';
    }
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final res = entry.result;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandRadii.card),
        side: BorderSide(
          color: res.isFound ? BrandColors.brandGreen : BrandColors.outlineVariant,
          width: res.isFound ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top row: Source badge, normalized barcode, timestamp
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    _formatSource(entry.source),
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    res.normalizedBarcode,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  _formatTime(entry.timestamp),
                  style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Body based on result type
            switch (res) {
              BarcodeFoundProduct(:final product) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: BrandColors.brandGreen.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.check_circle, color: BrandColors.brandGreen, size: 24),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.product.name,
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              MoneyText(
                                piasters: product.product.sellPrice,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: BrandColors.brandGreen,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'الرصيد: ${Qty(product.stockMilli).format(product.unit.name)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: product.isNegativeStock
                                      ? BrandColors.error
                                      : BrandColors.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              BarcodeFoundPackage(:final package, :final product) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: BrandColors.secondaryContainer.withValues(alpha: 0.5),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.inventory, color: BrandColors.brandAmber, size: 24),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'طرد / كرتونة: ${package.name}',
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                          ),
                          Text(
                            'المنتج الأصلي: ${product.product.name} (معامل: ${package.factorMilli / 1000})',
                            style: const TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                          if (package.sellPrice != null)
                            MoneyText(
                              piasters: package.sellPrice!,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: BrandColors.secondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              BarcodeNotFound(:final rawBarcode) => Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: BrandColors.warning.withValues(alpha: 0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.help_outline, color: BrandColors.warning, size: 24),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'منتج غير مسجل',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            'لم يتم العثور على أي منتج يطابق هذا الباركود.',
                            style: TextStyle(fontSize: 12, color: BrandColors.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => onQuickAdd(rawBarcode),
                      child: const Text('إضافة الآن'),
                    ),
                  ],
                ),
            },
          ],
        ),
      ),
    );
  }
}
