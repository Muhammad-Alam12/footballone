import 'dart:async';

import 'package:flutter/material.dart';

/// Calls [onTick] every [interval] while the widget is visible: the app is
/// in the foreground, its route is on top and its tab is selected
/// (inactive tabs run with tickers disabled).
class LiveRefresher extends StatefulWidget {
  const LiveRefresher({
    super.key,
    required this.child,
    required this.onTick,
    required this.enabled,
    this.interval = const Duration(seconds: 30),
  });

  final Widget child;
  final VoidCallback onTick;
  final bool enabled;
  final Duration interval;

  @override
  State<LiveRefresher> createState() => _LiveRefresherState();
}

class _LiveRefresherState extends State<LiveRefresher> with WidgetsBindingObserver {
  Timer? _timer;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(widget.interval, (_) => _tick());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasForeground = _foreground;
    _foreground = state == AppLifecycleState.resumed;
    // Catch up immediately when the user comes back to the app.
    if (_foreground && !wasForeground) _tick();
  }

  void _tick() {
    if (!mounted || !widget.enabled || !_foreground) return;
    if (!TickerMode.valuesOf(context).enabled) return;
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) return;
    widget.onTick();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
