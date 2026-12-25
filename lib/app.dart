import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/library_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

/// Root widget configuring full Arabic RTL localization and dynamic reader surface theming.
class MudawwinApp extends StatefulWidget {
  const MudawwinApp({super.key, this.appState});

  final AppState? appState;

  @override
  State<MudawwinApp> createState() => _MudawwinAppState();
}

class _MudawwinAppState extends State<MudawwinApp> {
  late final AppState _appState;
  late final bool _ownsState;

  @override
  void initState() {
    super.initState();
    _ownsState = widget.appState == null;
    _appState = widget.appState ?? AppState();
    _appState.addListener(_onChanged);
    if (_ownsState) {
      _appState.initialize();
    }
  }

  @override
  void dispose() {
    _appState.removeListener(_onChanged);
    if (_ownsState) {
      _appState.dispose();
    }
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final isDark = _appState.surfaceMode == ReaderSurfaceMode.dark;

    return MaterialApp(
      title: 'book now',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      theme: AppTheme.lightTheme(),
      darkTheme: AppTheme.darkTheme(),
      home: LibraryScreen(appState: _appState),
    );
  }
}
