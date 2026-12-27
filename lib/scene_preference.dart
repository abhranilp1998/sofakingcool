import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'landscape.dart';
import 'scene_url_stub.dart' if (dart.library.js_interop) 'scene_url_web.dart';

/// Explicit preview links take precedence without replacing a saved choice.
class ScenePreference {
  static const _key = 'sofakingcool.scene';
  static Future<Landscape> read({String? preview}) async {
    for (final item in Landscape.values) {
      if (item.name == preview) return item;
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      return Landscape.parse(prefs.getString(_key));
    } catch (error) {
      debugPrint('Scene storage unavailable: $error');
      return Landscape.lake;
    }
  }

  static Future<void> save(Landscape value) async {
    try {
      updateSceneUrl(value.name);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, value.name);
    } catch (error) {
      // The selector also works in browsers that prohibit persistent storage.
      debugPrint('Could not persist scene: $error');
    }
  }
}
