import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:video_compress/video_compress.dart';

class VideoCompressionService {
  static VideoCompressionService? _instance;
  static VideoCompressionService get instance => _instance ??= VideoCompressionService._();
  
  VideoCompressionService._();

  /// Compress a video file with progress callback
  Future<File?> compressVideo(
    File videoFile, {
    VideoQuality quality = VideoQuality.MediumQuality,
    Function(double progress)? onProgress,
    Function(String status)? onStatusChange,
  }) async {
    if (!await videoFile.exists()) {
      throw Exception('Video file does not exist');
    }

    try {
      onStatusChange?.call('Analyzing video...');
      
      // Get video info first
      final info = await VideoCompress.getMediaInfo(videoFile.path);
      final originalSize = videoFile.lengthSync();
      
      debugPrint('Original video info:');
      debugPrint('  Size: ${(originalSize / 1024 / 1024).toStringAsFixed(1)} MB');
      debugPrint('  Duration: ${info.duration}ms');
      debugPrint('  Width: ${info.width}');
      debugPrint('  Height: ${info.height}');
      
      onStatusChange?.call('Starting compression...');
      
      // Set up compression subscription for progress
      VideoCompress.compressProgress$.subscribe((progress) {
        onProgress?.call(progress / 100.0);
      });

      // We don't need to manually set output path - video_compress handles it

      onStatusChange?.call('Compressing video...');
      
      // Compress the video
      final compressedInfo = await VideoCompress.compressVideo(
        videoFile.path,
        quality: quality,
        deleteOrigin: false, // Keep original file
        includeAudio: true,
        frameRate: 30, // Limit frame rate to reduce size
      );

      if (compressedInfo?.path == null) {
        throw Exception('Video compression failed - no output file');
      }

      final compressedFile = File(compressedInfo!.path!);
      if (!await compressedFile.exists()) {
        throw Exception('Compressed video file not found');
      }

      final compressedSize = compressedFile.lengthSync();
      final compressionRatio = ((originalSize - compressedSize) / originalSize * 100);
      
      debugPrint('Compression completed:');
      debugPrint('  Original: ${(originalSize / 1024 / 1024).toStringAsFixed(1)} MB');
      debugPrint('  Compressed: ${(compressedSize / 1024 / 1024).toStringAsFixed(1)} MB');
      debugPrint('  Reduction: ${compressionRatio.toStringAsFixed(1)}%');
      
      onStatusChange?.call('Compression completed');
      onProgress?.call(1.0);

      return compressedFile;
    } catch (e) {
      debugPrint('Video compression error: $e');
      onStatusChange?.call('Compression failed');
      rethrow;
    } finally {
      // Clean up subscription - video_compress handles this automatically
    }
  }

  /// Get video information
  Future<MediaInfo> getVideoInfo(String videoPath) async {
    return await VideoCompress.getMediaInfo(videoPath);
  }

  /// Cancel ongoing compression
  Future<void> cancelCompression() async {
    await VideoCompress.cancelCompression();
  }

  /// Delete temporary compressed files
  Future<void> cleanupTemporaryFiles() async {
    try {
      await VideoCompress.deleteAllCache();
    } catch (e) {
      debugPrint('Error cleaning up temporary files: $e');
    }
  }

  /// Get optimal compression quality based on file size
  VideoQuality getOptimalQuality(int fileSizeBytes) {
    final sizeMB = fileSizeBytes / (1024 * 1024);
    
    if (sizeMB > 100) {
      return VideoQuality.LowQuality; // Aggressive compression for very large files
    } else if (sizeMB > 50) {
      return VideoQuality.MediumQuality; // Balanced compression
    } else {
      return VideoQuality.DefaultQuality; // Light compression for smaller files
    }
  }

  /// Estimate compressed file size
  double estimateCompressedSize(int originalSize, VideoQuality quality) {
    double compressionFactor;
    switch (quality) {
      case VideoQuality.LowQuality:
        compressionFactor = 0.3; // 70% reduction
        break;
      case VideoQuality.MediumQuality:
        compressionFactor = 0.5; // 50% reduction
        break;
      case VideoQuality.DefaultQuality:
        compressionFactor = 0.7; // 30% reduction
        break;
      default:
        compressionFactor = 0.5;
    }
    return originalSize * compressionFactor;
  }
}

/// Extension to make VideoQuality more readable
extension VideoQualityExtension on VideoQuality {
  String get displayName {
    switch (this) {
      case VideoQuality.LowQuality:
        return 'Low (Fastest)';
      case VideoQuality.MediumQuality:
        return 'Medium (Balanced)';
      case VideoQuality.DefaultQuality:
        return 'Default (Good)';
      default:
        return 'Medium';
    }
  }
}