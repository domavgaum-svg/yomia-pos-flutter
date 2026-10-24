import 'package:flutter/material.dart';
import '../../../../app/theme/brand_tokens.dart';

class ParkCartDialog extends StatefulWidget {
  const ParkCartDialog({super.key});

  static Future<String?> show(BuildContext context) {
    return showDialog<String>(
      context: context,
      builder: (_) => const ParkCartDialog(),
    );
  }

  @override
  State<ParkCartDialog> createState() => _ParkCartDialogState();
}

class _ParkCartDialogState extends State<ParkCartDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('تعليق الفاتورة'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'سيتم حفظ أصناف الفاتورة الحالية في الفواتير المعلقة لفتح فاتورة جديدة.',
            style: TextStyle(color: BrandColors.onSurfaceVariant, fontSize: 13),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'اسم الفاتورة (اختياري)',
              hintText: 'مثال: طاولة 3، عميل نقدي',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(BrandRadii.input),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: BrandColors.primary,
            foregroundColor: Colors.white,
          ),
          onPressed: () {
            Navigator.of(context).pop(_controller.text.trim());
          },
          child: const Text('تعليق الفاتورة'),
        ),
      ],
    );
  }
}
