import 'package:flutter/material.dart';
import '../../../../app/theme/brand_tokens.dart';
import '../../../../core/quantity/qty.dart';
import '../../../../core/widgets/app_button.dart';

class QuantityEditSheet extends StatefulWidget {
  const QuantityEditSheet({
    required this.initialQty,
    required this.unitName,
    required this.onSubmitted,
    super.key,
  });

  final Qty initialQty;
  final String unitName;
  final ValueChanged<Qty> onSubmitted;

  @override
  State<QuantityEditSheet> createState() => _QuantityEditSheetState();
}

class _QuantityEditSheetState extends State<QuantityEditSheet> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    final text = widget.initialQty.isWhole
        ? widget.initialQty.units.toString()
        : (widget.initialQty.milli / 1000).toStringAsFixed(3).replaceAll(RegExp(r'0+$'), '');
    _controller = TextEditingController(text: text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    try {
      final qty = Qty.fromInput(_controller.text);
      if (qty.milli <= 0) {
        setState(() => _error = 'يجب إدخال كمية أكبر من صفر');
        return;
      }
      widget.onSubmitted(qty);
    } catch (_) {
      setState(() => _error = 'صيغة الكمية غير صحيحة');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: const BoxDecoration(
        color: BrandColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(BrandRadii.bottomSheet)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'تعديل الكمية (${widget.unitName})',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: BrandColors.ink,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: BrandColors.primary,
            ),
            decoration: InputDecoration(
              hintText: '0',
              errorText: _error,
              suffixText: widget.unitName,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(BrandRadii.input),
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  text: 'حفظ الكمية',
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
