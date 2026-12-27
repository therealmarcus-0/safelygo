import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

/// Loads the "liquid glass" lens shader once and hands out copies of it.
///
/// The lens only works on Flutter's Impeller renderer. If Impeller is off, or the
/// shader fails to load for any reason, [refraction] returns null and glass panels
/// quietly stay plain frosted glass. Nothing ever crashes because of this.
class GlassShaders {
  GlassShaders._();

  static ui.FragmentProgram? _refraction;
  static Future<void>? _loading;

  /// Becomes true once the shader program has loaded (panels rebuild when it does).
  static final ValueNotifier<bool> ready = ValueNotifier(false);

  /// Can this phone draw the lens at all? (Needs Impeller.)
  static bool get supported => ui.ImageFilter.isShaderFilterSupported;

  /// Starts loading (safe to call many times).
  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    if (!supported) return;
    try {
      _refraction = await ui.FragmentProgram.fromAsset('shaders/liquid_refract.frag');
      ready.value = true;
    } catch (error) {
      // Stay with frosted glass. (No coordinates or personal data in this message.)
      debugPrint('Liquid glass shader not available, using frosted glass: $error');
    }
  }

  /// A fresh lens shader for a panel with this corner radius, or null if
  /// the lens is not available. The caller must dispose it.
  static ui.FragmentShader? refraction({required double radius, required double bevel}) {
    final program = _refraction;
    if (program == null || !supported) return null;
    final shader = program.fragmentShader();
    // Floats 0 and 1 are the panel size, filled in by the engine. Ours start at 2.
    shader.setFloat(2, radius);
    shader.setFloat(3, bevel);
    return shader;
  }
}
