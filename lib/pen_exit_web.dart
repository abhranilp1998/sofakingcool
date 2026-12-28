import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// A hovering S Pen can leave proximity anywhere over the document, without
/// crossing an edge. Listen for departure at the outer edge of the page.
void Function() listenForPenExit(void Function() exit) {
  final leave = ((web.PointerEvent event) {
    if (event.pointerType == 'pen') exit();
  }).toJS;
  final blur = ((web.Event _) => exit()).toJS;
  final root = web.document.documentElement!;
  root.addEventListener('pointerleave', leave);
  web.window.addEventListener('blur', blur);
  return () {
    root.removeEventListener('pointerleave', leave);
    web.window.removeEventListener('blur', blur);
  };
}
