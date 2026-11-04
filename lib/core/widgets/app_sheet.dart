import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app/theme/brand_tokens.dart';

/// Standard modal bottom sheet wrapper for the entire app.
///
/// Guarantees:
/// 1. Always has a [Material] ancestor (prevents transparent overlay freezes and styling crashes).
/// 2. Bounded height (max 88% of screen height) to prevent infinite layout overflow.
/// 3. Fully responsive to virtual keyboard insets ([viewInsets.bottom] + [SafeArea]).
/// 4. [isDismissible] and [enableDrag] default to true.
/// 5. Safe pop semantics with either the root navigator or current context navigator.
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  String? title,
  bool isDismissible = true,
  bool enableDrag = true,
  double maxHeightFraction = 0.88,
  bool useRootNavigator = true,
  Color? backgroundColor,
  bool fullHeight = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: enableDrag,
    useRootNavigator: useRootNavigator,
    backgroundColor: Colors.transparent,
    builder: (modalContext) {
      final mediaQuery = MediaQuery.of(modalContext);
      final maxHeight = mediaQuery.size.height * maxHeightFraction;

      return AppSheetContainer(
        maxHeight: maxHeight,
        backgroundColor: backgroundColor ?? BrandColors.surface,
        enableDrag: enableDrag,
        fullHeight: fullHeight,
        child: Builder(
          builder: (childContext) {
            try {
              return builder(childContext);
            } catch (error, stack) {
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stack,
                  library: 'app_sheet',
                  context: ErrorDescription('while building app sheet content'),
                ),
              );
              return _AppSheetErrorFallback(
                error: error,
                onDismiss: () => Navigator.of(childContext, rootNavigator: useRootNavigator).maybePop(),
              );
            }
          },
        ),
      );
    },
  );
}

/// A container that guarantees a [Material] ancestor, bounded height, and keyboard padding.
class AppSheetContainer extends StatelessWidget {
  const AppSheetContainer({
    super.key,
    required this.child,
    required this.maxHeight,
    this.backgroundColor = BrandColors.surface,
    this.enableDrag = true,
    this.fullHeight = false,
  });

  final Widget child;
  final double maxHeight;
  final Color backgroundColor;
  final bool enableDrag;
  final bool fullHeight;

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return AnimatedPadding(
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: Material(
        color: backgroundColor,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        clipBehavior: Clip.antiAlias,
        child: SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: maxHeight,
            ),
            child: MediaQuery.removeViewInsets(
              context: context,
              removeBottom: true,
              child: Column(
                mainAxisSize: fullHeight ? MainAxisSize.max : MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (enableDrag)
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: BrandColors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                  if (fullHeight)
                    Expanded(child: child)
                  else
                    Flexible(
                      fit: FlexFit.loose,
                      child: child,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppSheetErrorFallback extends StatelessWidget {
  const _AppSheetErrorFallback({
    required this.error,
    required this.onDismiss,
  });

  final Object error;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline, color: BrandColors.error, size: 48),
          const SizedBox(height: 16),
          const Text(
            'حدث خطأ غير متوقع أثناء فتح هذه النافذة',
            style: TextStyle(
              fontFamily: 'Cairo',
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: BrandColors.ink,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            kDebugMode
                ? error.toString()
                : 'يمكنك إغلاق النافذة والمحاولة مرة أخرى دون فقد أي بيانات',
            style: const TextStyle(
              fontFamily: 'Cairo',
              fontSize: 12,
              color: BrandColors.onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onDismiss,
            icon: const Icon(Icons.close, size: 18),
            label: const Text(
              'رجوع',
              style: TextStyle(fontFamily: 'Cairo', fontWeight: FontWeight.bold),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: BrandColors.primary,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }
}
