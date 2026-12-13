import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:volleylive/core/services/video_storage_service.dart';
import 'package:volleylive/presentation/services/scoreboard_widget_burner.dart';

/// Podsumowanie operacji czyszczenia plików tymczasowych aplikacji.
class TempCleanupReport {
  final int deletedFilesCount;
  final int deletedDirectoriesCount;
  final int freedBytes;
  final List<String> errors;

  const TempCleanupReport({
    this.deletedFilesCount = 0,
    this.deletedDirectoriesCount = 0,
    this.freedBytes = 0,
    this.errors = const [],
  });

  int get totalDeletedEntries => deletedFilesCount + deletedDirectoriesCount;

  String get formattedFreedSize => TempFileCleanupService.formatBytes(freedBytes);
}

/// Szacunek rozmiaru i liczby plików tymczasowych gotowych do posprzątania.
class TempStorageEstimate {
  final int fileCount;
  final int totalBytes;

  const TempStorageEstimate({
    this.fileCount = 0,
    this.totalBytes = 0,
  });

  bool get hasArtifacts => fileCount > 0 || totalBytes > 0;

  String get formattedSize => TempFileCleanupService.formatBytes(totalBytes);
}

/// Serwis odpowiedzialny za bezpieczne sprzątanie wyłącznie znanych plików i katalogów
/// tymczasowych tworzonych przez CameraMobile4Sport na smartfonie.
///
/// NIGDY nie usuwa zapisanych nagrań MP4 meczów, ustawień użytkownika ani kluczy OAuth.
class TempFileCleanupService {
  static const List<String> _tempFilePrefixes = [
    'scoreboard_overlay_',
    'scoreboard_single_',
    '.storage_check_',
  ];

  static const List<String> _tempFileSuffixes = [
    '.temp_burn.mp4',
  ];

  static const List<String> _tempDirPrefixes = [
    'remote_frames_',
  ];

  static const List<String> _recordingDirOrphanSuffixes = [
    '.temp_burn.mp4',
  ];

  static const List<String> _recordingDirOrphanPrefixes = [
    '.storage_check_',
  ];

  /// Formatuje rozmiar w bajtach na czytelny ciąg (B / KB / MB / GB).
  static String formatBytes(int bytes) {
    if (bytes <= 0) return '0 B';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    }
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  /// Sprawdza, czy nazwa pliku w katalogu temp należy do znanych artefaktów tymczasowych aplikacji.
  static bool isKnownTempFileName(String name) {
    for (final prefix in _tempFilePrefixes) {
      if (name.startsWith(prefix)) return true;
    }
    for (final suffix in _tempFileSuffixes) {
      if (name.endsWith(suffix)) return true;
    }
    return false;
  }

  /// Sprawdza, czy nazwa katalogu w katalogu temp należy do znanych katalogów tymczasowych aplikacji.
  static bool isKnownTempDirName(String name) {
    for (final prefix in _tempDirPrefixes) {
      if (name.startsWith(prefix)) return true;
    }
    return false;
  }

  /// Sprawdza, czy plik w katalogu nagrań jest osieroconym plikiem tymczasowym (nigdy finalnym MP4).
  static bool isKnownRecordingOrphanFileName(String name) {
    for (final suffix in _recordingDirOrphanSuffixes) {
      if (name.endsWith(suffix)) return true;
    }
    for (final prefix in _recordingDirOrphanPrefixes) {
      if (name.startsWith(prefix) && name.endsWith('.tmp')) return true;
    }
    return false;
  }

  /// Zbiera unikalną listę katalogów tymczasowych do przeskanowania.
  static Future<List<Directory>> _resolveTempDirectories({
    List<Directory>? overrideTempDirs,
  }) async {
    if (overrideTempDirs != null) {
      return overrideTempDirs;
    }
    if (kIsWeb) return const [];

    final dirs = <String, Directory>{};
    try {
      final sysTemp = Directory.systemTemp;
      if (sysTemp.existsSync()) {
        dirs[sysTemp.path] = sysTemp;
      }
    } catch (_) {}

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      try {
        final appTemp = await getTemporaryDirectory();
        if (appTemp.existsSync()) {
          dirs[appTemp.path] = appTemp;
        }
      } catch (_) {}
    }

    return dirs.values.toList();
  }

  /// Zbiera katalogi nagrań, w których mogą pozostać osierocone pliki `.temp_burn.mp4` lub `.storage_check_*.tmp`.
  static Future<List<Directory>> _resolveRecordingDirectories({
    List<Directory>? overrideRecordingDirs,
  }) async {
    if (overrideRecordingDirs != null) {
      return overrideRecordingDirs;
    }
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) {
      return const [];
    }

    final dirs = <String, Directory>{};
    final storage = VideoStorageService();
    for (final preset in VideoStorageService.defaultPresets) {
      try {
        final dir = await storage.getMasterRecordingDirectory(preset.relativeSubPath);
        if (dir.existsSync()) {
          dirs[dir.path] = dir;
        }
      } catch (_) {}
    }
    return dirs.values.toList();
  }

  /// Szacuje rozmiar i liczbę plików tymczasowych możliwych do zwolnienia przy wyłączaniu.
  static Future<TempStorageEstimate> estimateReclaimableBytes({
    List<Directory>? overrideTempDirs,
    List<Directory>? overrideRecordingDirs,
  }) async {
    if (kIsWeb) return const TempStorageEstimate();

    int fileCount = 0;
    int totalBytes = 0;

    final tempDirs = await _resolveTempDirectories(
      overrideTempDirs: overrideTempDirs,
    );
    for (final dir in tempDirs) {
      try {
        await for (final entity in dir.list(followLinks: false)) {
          final name = _baseName(entity.path);
          if (entity is File && isKnownTempFileName(name)) {
            fileCount++;
            totalBytes += await _safeFileLength(entity);
          } else if (entity is Directory && isKnownTempDirName(name)) {
            final stats = await _measureDirectory(entity);
            fileCount += stats.$1;
            totalBytes += stats.$2;
          }
        }
      } catch (_) {}
    }

    final recordingDirs = await _resolveRecordingDirectories(
      overrideRecordingDirs: overrideRecordingDirs,
    );
    for (final dir in recordingDirs) {
      try {
        await for (final entity in dir.list(followLinks: false)) {
          final name = _baseName(entity.path);
          if (entity is File && isKnownRecordingOrphanFileName(name)) {
            fileCount++;
            totalBytes += await _safeFileLength(entity);
          }
        }
      } catch (_) {}
    }

    return TempStorageEstimate(fileCount: fileCount, totalBytes: totalBytes);
  }

  /// Czyści wszystkie znane pliki i katalogi tymczasowe aplikacji.
  /// Jeśli podano [olderThan], usuwa tylko elementy zmodyfikowane wcześniej niż `now - olderThan`.
  static Future<TempCleanupReport> cleanupAllTemporaryFiles({
    Duration? olderThan,
    bool clearInMemoryOverlayCache = true,
    List<Directory>? overrideTempDirs,
    List<Directory>? overrideRecordingDirs,
  }) async {
    if (kIsWeb) return const TempCleanupReport();

    int deletedFiles = 0;
    int deletedDirs = 0;
    int freedBytes = 0;
    final errors = <String>[];
    final cutoff = olderThan != null ? DateTime.now().subtract(olderThan) : null;

    final tempDirs = await _resolveTempDirectories(
      overrideTempDirs: overrideTempDirs,
    );
    for (final dir in tempDirs) {
      try {
        await for (final entity in dir.list(followLinks: false)) {
          final name = _baseName(entity.path);
          if (entity is File && isKnownTempFileName(name)) {
            if (cutoff != null && !await _isOlderThan(entity, cutoff)) {
              continue;
            }
            final size = await _safeFileLength(entity);
            try {
              await entity.delete();
              deletedFiles++;
              freedBytes += size;
            } catch (e) {
              errors.add('File $name: $e');
            }
          } else if (entity is Directory && isKnownTempDirName(name)) {
            if (cutoff != null && !await _isOlderThan(entity, cutoff)) {
              continue;
            }
            final stats = await _measureDirectory(entity);
            try {
              await entity.delete(recursive: true);
              deletedDirs++;
              deletedFiles += stats.$1;
              freedBytes += stats.$2;
            } catch (e) {
              errors.add('Dir $name: $e');
            }
          }
        }
      } catch (e) {
        errors.add('Temp scan ${dir.path}: $e');
      }
    }

    final recordingDirs = await _resolveRecordingDirectories(
      overrideRecordingDirs: overrideRecordingDirs,
    );
    for (final dir in recordingDirs) {
      try {
        await for (final entity in dir.list(followLinks: false)) {
          final name = _baseName(entity.path);
          if (entity is File && isKnownRecordingOrphanFileName(name)) {
            if (cutoff != null && !await _isOlderThan(entity, cutoff)) {
              continue;
            }
            final size = await _safeFileLength(entity);
            try {
              await entity.delete();
              deletedFiles++;
              freedBytes += size;
            } catch (e) {
              errors.add('Orphan $name: $e');
            }
          }
        }
      } catch (e) {
        errors.add('Rec scan ${dir.path}: $e');
      }
    }

    if (clearInMemoryOverlayCache) {
      ScoreboardWidgetBurner.latestOverlayImagePath = null;
      ScoreboardWidgetBurner.latestCapturedPngBytes = null;
    }

    return TempCleanupReport(
      deletedFilesCount: deletedFiles,
      deletedDirectoriesCount: deletedDirs,
      freedBytes: freedBytes,
      errors: errors,
    );
  }

  /// Nieblokujące sprzątanie starych artefaktów przy starcie aplikacji (po ewentualnym
  /// wcześniejszym ubiciu procesu przez system Android/iOS lub rozładowaniu baterii).
  static Future<TempCleanupReport> cleanupStaleFilesOnStartup({
    Duration staleThreshold = const Duration(hours: 1),
  }) async {
    try {
      return await cleanupAllTemporaryFiles(
        olderThan: staleThreshold,
        clearInMemoryOverlayCache: false,
      );
    } catch (e) {
      debugPrint('[TempFileCleanupService] Startup stale cleanup ignored: $e');
      return const TempCleanupReport();
    }
  }

  static String _baseName(String path) {
    final normalized = path.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    return idx >= 0 ? normalized.substring(idx + 1) : normalized;
  }

  static Future<int> _safeFileLength(File file) async {
    try {
      return await file.length();
    } catch (_) {
      return 0;
    }
  }

  static Future<bool> _isOlderThan(FileSystemEntity entity, DateTime cutoff) async {
    try {
      final stat = await entity.stat();
      return stat.modified.isBefore(cutoff);
    } catch (_) {
      return false;
    }
  }

  static Future<(int, int)> _measureDirectory(Directory dir) async {
    int files = 0;
    int bytes = 0;
    try {
      await for (final entity in dir.list(recursive: true, followLinks: false)) {
        if (entity is File) {
          files++;
          bytes += await _safeFileLength(entity);
        }
      }
    } catch (_) {}
    return (files, bytes);
  }
}
