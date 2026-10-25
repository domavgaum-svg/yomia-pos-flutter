import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    required this.body,
    super.key,
    this.title,
    this.actions,
    this.shiftChip,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.bottom,
  });

  final String? title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? shiftChip;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final PreferredSizeWidget? bottom;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: title != null || shiftChip != null || actions != null || bottom != null
          ? AppBar(
              title: shiftChip ?? (title != null ? Text(title!) : null),
              actions: actions,
              bottom: bottom ??
                  const PreferredSize(
                    preferredSize: Size.fromHeight(1),
                    child: Divider(height: 1, color: AppColors.border),
                  ),
            )
          : null,
      body: SafeArea(child: body),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
    );
  }
}
