import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:peluna/config/router.dart';
import 'package:peluna/providers/theme_providers.dart';
import 'package:peluna/views/widgets/lock_gate.dart';

class Peluna extends ConsumerWidget {
  const Peluna({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final themeSettings = ref.watch(themeSettingsProvider);
    final spec = themeSettings.spec;
    final options = themeSettings.options;

    return MaterialApp.router(
      routerConfig: router,
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: spec.build(Brightness.light, options),
      darkTheme: spec.build(Brightness.dark, options),
      builder: (context, child) =>
          _LockHost(child: child ?? const SizedBox.shrink()),
    );
  }
}

/// Gives [LockGate] an [Overlay] to live in.
///
/// `MaterialApp.builder` wraps the navigator, so without this the lock screen
/// would sit above the app's own overlay and widgets such as tooltips or text
/// selection would fail to find one.
class _LockHost extends StatefulWidget {
  const _LockHost({required this.child});

  final Widget child;

  @override
  State<_LockHost> createState() => _LockHostState();
}

class _LockHostState extends State<_LockHost> {
  late final OverlayEntry _entry = OverlayEntry(
    builder: (_) => LockGate(child: widget.child),
  );

  @override
  void didUpdateWidget(covariant _LockHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.child, widget.child)) {
      _entry.markNeedsBuild();
    }
  }

  @override
  void dispose() {
    _entry
      ..remove()
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_entry]);
}
