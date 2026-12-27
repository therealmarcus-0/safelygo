import 'package:flutter/material.dart';

import 'glass_panel.dart';

/// Opens a bottom sheet made of liquid glass (instead of the plain Material sheet).
/// [builder] draws what goes inside; it already sits in a [SafeArea] with padding.
Future<T?> showGlassSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool scrollable = false,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: scrollable,
    backgroundColor: Colors.transparent,
    elevation: 0,
    barrierColor: const Color(0x99060C16),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
        child: GlassPanel(
          radius: 28,
          liquid: true,
          blur: 26,
          padding: const EdgeInsets.all(24),
          child: builder(sheetContext),
        ),
      ),
    ),
  );
}
