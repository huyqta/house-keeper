import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Where captured photos live on the device until sync uploads them.
class PhotoFiles {
  new(this._root);

  /// `<app documents>/assets`.
  factory device() => PhotoFiles(() async {
    final docs = await getApplicationDocumentsDirectory();
    return Directory(p.join(docs.path, 'assets'));
  });

  final Future<Directory> Function() _root;
  Directory? _dir;

  Future<Directory> _folder() async =>
      _dir ??= await (await _root()).create(recursive: true);

  Future<File> file(String name) async =>
      File(p.join((await _folder()).path, name));

  Future<void> write(String name, Uint8List bytes) async {
    final f = await file(name);
    // Write then rename so a crash never leaves half a photo.
    final tmp = File('${f.path}.part');
    await tmp.writeAsBytes(bytes, flush: true);
    await tmp.rename(f.path);
  }

  Future<Uint8List> read(String name) async =>
      await (await file(name)).readAsBytes();

  Future<void> delete(String name) async {
    final f = await file(name);
    if (f.existsSync()) await f.delete();
  }
}
