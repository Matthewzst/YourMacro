import 'package:flutter/material.dart';
import 'package:your_macro/screens/auth/auth_screen.dart';
import 'package:your_macro/screens/main_screen.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final session = AppSession()..initialize();
  runApp(YourMacroApp(session: session));
}

class YourMacroApp extends StatefulWidget {
  final AppSession? session;

  const YourMacroApp({super.key, this.session});

  @override
  State<YourMacroApp> createState() => _YourMacroAppState();
}

class _YourMacroAppState extends State<YourMacroApp> {
  late final AppSession _session;

  @override
  void initState() {
    super.initState();
    if (widget.session != null) {
      _session = widget.session!;
    } else {
      _session = AppSession()..initialize();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: _session,
      child: AnimatedBuilder(
        animation: _session,
        builder: (context, _) {
          return MaterialApp(
            title: 'YourMacro',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: _session.themeMode,
            home: const _AppRootGate(),
          );
        },
      ),
    );
  }
}

class _AppRootGate extends StatelessWidget {
  const _AppRootGate();

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    if (session.isInitializing) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    return session.isAuthenticated ? const MainScreen() : const AuthScreen();
  }
}
