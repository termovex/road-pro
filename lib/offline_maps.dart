import 'dart:io';
import 'package:archive/archive.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Offline packages are explicitly imported by the user; no public OSM
/// tile server is prefetched or scraped.
class OfflineMaps {
  static bool enabled = false;
  static final revision = ValueNotifier<int>(0);
  static String? directory;
  static const _maxArchive = 80 * 1024 * 1024;
  static const _maxExtracted = 240 * 1024 * 1024;

  static Future<void> load(SharedPreferences prefs) async {
    final root = await getApplicationDocumentsDirectory();
    final folder = Directory('${root.path}/roadpro_offline_tiles');
    directory = await folder.exists() ? folder.path : null;
    enabled = directory != null && (prefs.getBool('offline_tiles_enabled') ?? false);
  }

  static Future<void> setEnabled(bool value, SharedPreferences prefs) async {
    enabled = value && directory != null;
    await prefs.setBool('offline_tiles_enabled', enabled);
    revision.value++;
  }

  static Future<void> clear() async {
    final path = directory;
    directory = null;
    enabled = false;
    if (path != null && await Directory(path).exists()) {
      await Directory(path).delete(recursive: true);
    }
    revision.value++;
  }

  static String get url => enabled && directory != null
      ? '$directory/{z}/{x}/{y}.png'
      : 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static Future<int?> importPackage(SharedPreferences prefs) async {
    const zipType = XTypeGroup(
      label: 'ZIP harita paketi',
      extensions: ['zip'],
      mimeTypes: ['application/zip', 'application/x-zip-compressed'],
      uniformTypeIdentifiers: ['public.zip-archive'],
    );
    final selected = await openFile(acceptedTypeGroups: [zipType]);
    if (selected == null) return null;
    if (await selected.length() > _maxArchive) throw Exception('ZIP en fazla 80 MB olabilir.');
    final root = await getApplicationDocumentsDirectory();
    final staging = await root.createTemp('roadpro_tiles_tmp_');
    final destination = Directory('${root.path}/roadpro_offline_tiles');
    final old = Directory('${root.path}/roadpro_offline_tiles_old');
    try {
      final bytes = await selected.readAsBytes();
      if (bytes.length > _maxArchive) throw Exception('ZIP en fazla 80 MB olabilir.');
      final archive = ZipDecoder().decodeBytes(bytes);
      final pattern = RegExp(r'^(\d{1,2})/(\d{1,7})/(\d{1,7})\.png$');
      var count = 0, total = 0;
      final paths = <String>{};
      for (final item in archive.files) {
        if (!item.isFile || item.isSymbolicLink) continue;
        final match = pattern.firstMatch(item.name);
        if (match == null) continue;
        final z = int.parse(match[1]!), x = int.parse(match[2]!), y = int.parse(match[3]!);
        if (z > 19 || x >= (1 << z) || y >= (1 << z)) continue;
        if (!paths.add(item.name)) throw Exception('Yinelenen karo yolu.');
        total += item.size;
        if (item.size <= 0 || item.size > 1024 * 1024 || total > _maxExtracted || count >= 10000) {
          throw Exception('Harita paketi boyut sınırını aşıyor.');
        }
        final content = item.readBytes();
        if (content == null || content.length != item.size || content.length < 8 ||
            content[0] != 137 || content[1] != 80 || content[2] != 78 || content[3] != 71) {
          throw Exception('Geçersiz PNG karo.');
        }
        final file = File('${staging.path}/${item.name}');
        await file.parent.create(recursive: true);
        await file.writeAsBytes(content);
        count++;
      }
      if (count == 0) throw Exception('ZIP içinde z/x/y.png biçiminde harita karosu bulunamadı.');
      if (await old.exists()) await old.delete(recursive: true);
      if (await destination.exists()) await destination.rename(old.path);
      try {
        await staging.rename(destination.path);
      } catch (_) {
        if (await old.exists()) await old.rename(destination.path);
        rethrow;
      }
      directory = destination.path;
      enabled = true;
      await prefs.setBool('offline_tiles_enabled', true);
      revision.value++;
      if (await old.exists()) await old.delete(recursive: true);
      return count;
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }
}
