import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/app_theme.dart';
import '../widgets/side_nav.dart';
import '../widgets/top_bar.dart';

class AppShellPage extends ConsumerWidget {
  const AppShellPage({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Row(
        children: [
          // ── Fixed left sidebar ───────────────────────────────────
          const SideNav(),

          // ── Main area (top bar + routed content) ────────────────
          Expanded(
            child: Column(
              children: [
                const TopBar(),
                Expanded(
                  child: Stack(
                    children: [
                      // Page content
                      child,
                      // Notification panel overlay (top-right)
                      const Positioned(
                        top: 8,
                        right: 8,
                        child: NotificationPanel(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
