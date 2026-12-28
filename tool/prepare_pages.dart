import 'dart:convert';
import 'dart:io';

/// Run once on a fresh release build. Version the programs and their textures
/// together so a returning browser can't pair new uniforms with old shaders.
void main() {
  final root = Directory('build/web');
  File file(String name) => File('${root.path}/$name');
  final version = jsonDecode(file('version.json').readAsStringSync());
  final id = 'v${version["version"]}-${version["build_number"]}';
  final index = file('index.html');
  final bootstrap = file('flutter_bootstrap.js');
  final html = index.readAsStringSync();
  final script = bootstrap.readAsStringSync();
  const entry = '"mainJsPath":"main.dart.js"';
  const loader = '_flutter.loader.load({';
  if (!html.contains('"flutter_bootstrap.js"') ||
      !script.contains(entry) ||
      !script.contains(loader)) {
    throw StateError(
      'Expected a fresh Flutter JS build with the default loader.',
    );
  }
  final release = Directory('${root.path}/$id')..createSync();
  Directory('${root.path}/assets').renameSync('${release.path}/assets');
  index.writeAsStringSync(
    html.replaceFirst('"flutter_bootstrap.js"', '"flutter_bootstrap.js?v=$id"'),
  );
  bootstrap.writeAsStringSync(
    script
        .replaceFirst(entry, '"mainJsPath":"main.dart.js?v=$id"')
        .replaceFirst(loader, '$loader\n  config: {assetBase: "./$id/"},'),
  );
  file('.nojekyll').createSync();
}
