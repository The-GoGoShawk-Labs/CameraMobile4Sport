import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:volleylive/core/services/temp_file_cleanup_service.dart';
import 'package:volleylive/presentation/services/scoreboard_widget_burner.dart';

void main() {
  group('TempFileCleanupService', () {
    late Directory mockTempDir;
    late Directory mockRecDir;

    setUp(() {
      mockTempDir = Directory.systemTemp.createTempSync('vl_test_temp_');
      mockRecDir = Directory.systemTemp.createTempSync('vl_test_rec_');
    });

    tearDown(() {
      if (mockTempDir.existsSync()) {
        mockTempDir.deleteSync(recursive: true);
      }
      if (mockRecDir.existsSync()) {
        mockRecDir.deleteSync(recursive: true);
      }
      ScoreboardWidgetBurner.latestOverlayImagePath = null;
      ScoreboardWidgetBurner.latestCapturedPngBytes = null;
    });

    test('formatBytes formats sizes cleanly', () {
      expect(TempFileCleanupService.formatBytes(0), '0 B');
      expect(TempFileCleanupService.formatBytes(512), '512 B');
      expect(TempFileCleanupService.formatBytes(2048), '2.0 KB');
      expect(TempFileCleanupService.formatBytes(5 * 1024 * 1024), '5.0 MB');
    });

    test('estimates and cleans only known temp artifacts, preserving user recordings', () async {
      // Znane pliki tymczasowe w tempDir
      final overlayLatest = File('${mockTempDir.path}/scoreboard_overlay_latest.png')
        ..writeAsBytesSync(List<int>.filled(1024, 1));
      final overlayStamped = File('${mockTempDir.path}/scoreboard_overlay_170000.png')
        ..writeAsBytesSync(List<int>.filled(2048, 2));
      final singlePng = File('${mockTempDir.path}/scoreboard_single_999.png')
        ..writeAsBytesSync(List<int>.filled(512, 3));
      final remoteFramesDir = Directory('${mockTempDir.path}/remote_frames_12345')
        ..createSync();
      File('${remoteFramesDir.path}/frame_000001.jpg')
        .writeAsBytesSync(List<int>.filled(4096, 4));
      File('${remoteFramesDir.path}/assembled_remote_rec.mp4')
        .writeAsBytesSync(List<int>.filled(8192, 5));

      // Obcy plik w tempDir — nie może zostać usunięty
      final foreignTempFile = File('${mockTempDir.path}/unrelated_app.txt')
        ..writeAsStringSync('keep me');

      // Katalog nagrań: finalne nagranie MP4 + osierocone pliki tymczasowe
      final savedMatchMp4 = File('${mockRecDir.path}/match_2026_05_01.mp4')
        ..writeAsBytesSync(List<int>.filled(10000, 9));
      final orphanBurn = File('${mockRecDir.path}/match_2026_05_01.mp4.temp_burn.mp4')
        ..writeAsBytesSync(List<int>.filled(3000, 7));
      final orphanCheck = File('${mockRecDir.path}/.storage_check_123.tmp')
        ..writeAsBytesSync(List<int>.filled(100, 8));

      ScoreboardWidgetBurner.latestOverlayImagePath = overlayLatest.path;
      ScoreboardWidgetBurner.latestCapturedPngBytes = Uint8List.fromList([1, 2, 3]);

      final estimate = await TempFileCleanupService.estimateReclaimableBytes(
        overrideTempDirs: [mockTempDir],
        overrideRecordingDirs: [mockRecDir],
      );

      // 3 pliki w temp + 2 pliki w remote_frames_12345 + 2 osierocone w recDir = 7
      expect(estimate.fileCount, 7);
      expect(estimate.totalBytes, 1024 + 2048 + 512 + 4096 + 8192 + 3000 + 100);
      expect(estimate.hasArtifacts, isTrue);

      final report = await TempFileCleanupService.cleanupAllTemporaryFiles(
        overrideTempDirs: [mockTempDir],
        overrideRecordingDirs: [mockRecDir],
      );

      expect(report.deletedDirectoriesCount, 1);
      expect(report.deletedFilesCount, 7);
      expect(report.freedBytes, estimate.totalBytes);
      expect(report.errors, isEmpty);

      // Wszystkie tymczasowe usunięte
      expect(overlayLatest.existsSync(), isFalse);
      expect(overlayStamped.existsSync(), isFalse);
      expect(singlePng.existsSync(), isFalse);
      expect(remoteFramesDir.existsSync(), isFalse);
      expect(orphanBurn.existsSync(), isFalse);
      expect(orphanCheck.existsSync(), isFalse);

      // Pliki chronione zachowane
      expect(foreignTempFile.existsSync(), isTrue);
      expect(savedMatchMp4.existsSync(), isTrue);

      // Cache w pamięci wyczyszczony
      expect(ScoreboardWidgetBurner.latestOverlayImagePath, isNull);
      expect(ScoreboardWidgetBurner.latestCapturedPngBytes, isNull);
    });

    test('olderThan skips fresh files during startup cleanup', () async {
      final freshOverlay = File('${mockTempDir.path}/scoreboard_overlay_fresh.png')
        ..writeAsBytesSync(List<int>.filled(512, 1));

      final report = await TempFileCleanupService.cleanupAllTemporaryFiles(
        olderThan: const Duration(hours: 1),
        clearInMemoryOverlayCache: false,
        overrideTempDirs: [mockTempDir],
        overrideRecordingDirs: [mockRecDir],
      );

      expect(report.deletedFilesCount, 0);
      expect(freshOverlay.existsSync(), isTrue);
    });
  });
}
