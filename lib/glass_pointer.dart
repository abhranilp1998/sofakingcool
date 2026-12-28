import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import 'pen_exit_stub.dart' if (dart.library.js_interop) 'pen_exit_web.dart';

/// The pane, water and sculpture share one pointer. A pen can move from hover
/// to contact and back without leaving proximity. A finger only has contact.
class GlassPointer extends ValueNotifier<Offset?> {
  GlassPointer() : super(null) {
    _stopListening = listenForPenExit(endPenHover);
  }

  late final VoidCallback _stopListening;
  PointerEvent? _pen;
  bool _penDown = false;
  bool _hovering = false;
  int? _device;

  void follow(PointerEvent event) {
    if (_penDown && event.kind != PointerDeviceKind.stylus) return;
    if (event.kind == PointerDeviceKind.stylus) {
      _pen = event;
      if (event is PointerHoverEvent) _hovering = true;
      if (event is PointerDownEvent) _penDown = true;
    }
    _device = event.device;
    value = event.position;
  }

  void release(PointerEvent event) {
    if (_device != event.device) return;
    if (event.kind == PointerDeviceKind.mouse) return;
    if (event.kind == PointerDeviceKind.stylus) {
      _penDown = false;
      if (_hovering) {
        follow(event);
        return;
      }
    }
    value = null;
  }

  void leave(PointerEvent event) {
    if (event.kind == PointerDeviceKind.stylus) {
      _pen = null;
      _penDown = false;
      _hovering = false;
    }
    if (_device == event.device) {
      _device = null;
      value = null;
    }
  }

  // Flutter web may report the pen's last in-bounds coordinates on departure.
  // End the hover for every MouseRegion, including the dial and raised buttons.
  void endPenHover() {
    final pen = _pen;
    if (pen == null) return;
    RendererBinding.instance.mouseTracker.updateWithEvent(
      PointerRemovedEvent(
        viewId: pen.viewId,
        kind: pen.kind,
        device: pen.device,
        position: pen.position,
      ),
      null,
    );
    leave(pen);
  }

  @override
  void dispose() {
    _stopListening();
    super.dispose();
  }
}
