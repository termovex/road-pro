import 'dart:async';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

/// The microphone is released on pointer cancellation, screen disposal and
/// app backgrounding. Multiple touches cannot accidentally leave it enabled.
class RoadProHoldToTalk extends StatefulWidget {
  final bool enabled;
  final ValueChanged<bool> onHold;
  final Widget child;
  const RoadProHoldToTalk({super.key, required this.enabled, required this.onHold, required this.child});

  @override
  State<RoadProHoldToTalk> createState() => _RoadProHoldToTalkState();
}

class _RoadProHoldToTalkState extends State<RoadProHoldToTalk> with WidgetsBindingObserver {
  int? _pointer;
  Timer? _limit;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _release() {
    final wasHeld = _pointer != null;
    _pointer = null;
    _limit?.cancel();
    if (wasHeld) widget.onHold(false);
  }

  @override
  void didUpdateWidget(covariant RoadProHoldToTalk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _release();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _release();
  }

  @override
  void dispose() {
    _release();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Basılı tutarak konuş, bırakınca mikrofon kapanır',
    enabled: widget.enabled,
    child: Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (event) {
        if (!widget.enabled || _pointer != null) return;
        _pointer = event.pointer;
        widget.onHold(true);
        _limit = Timer(const Duration(seconds: 45), _release);
      },
      onPointerUp: (event) { if (_pointer == event.pointer) _release(); },
      onPointerCancel: (event) { if (_pointer == event.pointer) _release(); },
      child: widget.child,
    ),
  );
}
