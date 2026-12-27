import 'package:web/web.dart' as web;

void updateSceneUrl(String name) {
  final uri = Uri.base;
  if (!uri.queryParameters.containsKey('scene')) return;
  final updated = uri.replace(
    queryParameters: {
      ...uri.queryParametersAll,
      'scene': [name],
    },
  );
  final history = web.window.history;
  history.replaceState(history.state, '', updated.toString());
}
