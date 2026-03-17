import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'presentation/pages/landing_page.dart';
import 'presentation/pages/app_shell_page.dart';
import 'presentation/pages/dashboard_page.dart';
import 'presentation/pages/project_detail_page.dart';
import 'presentation/pages/processing_page.dart';
import 'presentation/pages/preview_page_wrapper.dart';

final _router = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const LandingPage()),
    ShellRoute(
      builder: (context, state, child) => AppShellPage(child: child),
      routes: [
        GoRoute(
          path: '/app/dashboard',
          builder: (context, state) => const DashboardPage(),
        ),
        GoRoute(
          path: '/app/library',
          builder: (context, state) => const _PlaceholderPage(label: 'Library'),
        ),
        GoRoute(
          path: '/app/billing',
          builder: (context, state) => const _PlaceholderPage(label: 'Billing'),
        ),
        GoRoute(
          path: '/app/settings',
          builder: (context, state) =>
              const _PlaceholderPage(label: 'Settings'),
        ),
        GoRoute(
          path: '/app/project/:id/processing',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return ProcessingPage(projectId: id);
          },
        ),
        GoRoute(
          path: '/app/project/:id',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return ProjectDetailPage(projectId: id);
          },
        ),
        GoRoute(
          path: '/app/project/:id/preview',
          builder: (context, state) {
            final id = state.pathParameters['id']!;
            return PreviewPageWrapper(projectId: id);
          },
        ),
      ],
    ),
  ],
);

final appRouterProvider = Provider<GoRouter>((ref) {
  // Re-expose so widgets can access it.
  return _router;
});

class App extends ConsumerWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'SupaCut',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      routerConfig: _router,
    );
  }
}

class _PlaceholderPage extends StatelessWidget {
  const _PlaceholderPage({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        label,
        style: const TextStyle(color: Colors.white54, fontSize: 22),
      ),
    );
  }
}
