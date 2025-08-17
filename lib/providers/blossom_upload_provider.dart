import 'dart:io';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:mime/mime.dart';
import 'package:path/path.dart' as path;
import 'package:models/models.dart';
import '../services/video_compression_service.dart';

// Configuration provider for Blossom servers
final blossomConfigProvider = Provider<BlossomConfig>((ref) {
  return BlossomConfig();
});

// Upload service provider
final blossomUploaderProvider = Provider<BlossomUploader>((ref) {
  final config = ref.watch(blossomConfigProvider);
  return BlossomUploader(config: config);
});

class BlossomConfig {
  static const String defaultServer = 'https://blossom.primal.net';
  static const Duration authExpiration = Duration(hours: 1);
  static const int maxFileSize = 100 * 1024 * 1024; // 100MB
  
  static const Set<String> supportedMimeTypes = {
    'video/mp4',
    'video/webm',
    'video/quicktime',
    'video/avi',
    'video/x-msvideo',
    'image/jpeg',
    'image/png',
    'image/gif',
    'image/webp',
  };

  final String serverUrl;
  
  BlossomConfig({this.serverUrl = defaultServer});
}

class BlossomUploader {
  final BlossomConfig config;
  
  BlossomUploader({required this.config});
  
  Future<UploadResult> uploadFile(
    File file, {
    required Signer signer,
    Function(double)? onProgress,
  }) async {
    // Validate file
    await _validateFile(file);
    
    // Calculate file hash
    final bytes = await file.readAsBytes();
    final assetHash = sha256.convert(bytes).toString();
    final mimeType = lookupMimeType(file.path);
    final fileSize = bytes.length;
    
    onProgress?.call(0.1);
    
    // Check if file already exists
    final assetUrl = '${config.serverUrl}/$assetHash';
    final headResponse = await http.head(Uri.parse(assetUrl));
    
    if (headResponse.statusCode == 200) {
      onProgress?.call(1.0);
      return UploadResult(
        url: assetUrl,
        hash: assetHash,
        mimeType: mimeType,
        size: fileSize,
      );
    }
    
    onProgress?.call(0.3);
    
    // Create authorization event
    final partialAuth = PartialBlossomAuthorization()
      ..content = 'Upload ${path.basename(file.path)}'
      ..type = BlossomAuthorizationType.upload
      ..hash = assetHash
      ..mimeType = mimeType
      ..expiration = DateTime.now().add(BlossomConfig.authExpiration);
    
    final authorization = await partialAuth.signWith(signer);
    
    onProgress?.call(0.4);
    
    // Upload file
    final uploadUrl = '${config.serverUrl}/upload';
    final response = await http.put(
      Uri.parse(uploadUrl),
      body: bytes,
      headers: {
        if (mimeType != null) 'Content-Type': mimeType,
        'Authorization': 'Nostr ${base64Encode(utf8.encode(jsonEncode(authorization.toMap())))}',
      },
    );
    
    onProgress?.call(0.9);
    
    if (response.statusCode == 200) {
      onProgress?.call(1.0);
      return UploadResult(
        url: assetUrl,
        hash: assetHash,
        mimeType: mimeType,
        size: fileSize,
      );
    } else {
      throw BlossomUploadException(
        'Upload failed: ${response.statusCode} - ${response.body}',
      );
    }
  }
  
  Future<String?> uploadThumbnail(
    File videoFile, {
    required Signer signer,
    Function(double)? onProgress,
  }) async {
    try {
      // For now, we'll skip thumbnail generation
      // In a real implementation, you'd use video_thumbnail package
      // to extract a frame from the video
      return null;
    } catch (e) {
      // Thumbnail generation failed, but that's not critical
      return null;
    }
  }
  
  Future<void> _validateFile(File file) async {
    if (!await file.exists()) {
      throw BlossomUploadException('File does not exist');
    }
    
    final fileSize = await file.length();
    if (fileSize > BlossomConfig.maxFileSize) {
      throw BlossomUploadException(
        'File too large: $fileSize bytes (max: ${BlossomConfig.maxFileSize})',
      );
    }
    
    final mimeType = lookupMimeType(file.path);
    if (mimeType == null || !BlossomConfig.supportedMimeTypes.contains(mimeType)) {
      throw BlossomUploadException(
        'Unsupported file type: ${mimeType ?? 'unknown'}',
      );
    }
  }
}

class UploadResult {
  final String url;
  final String hash;
  final String? mimeType;
  final int size;
  
  UploadResult({
    required this.url,
    required this.hash,
    this.mimeType,
    required this.size,
  });
}

class BlossomUploadException implements Exception {
  final String message;
  BlossomUploadException(this.message);
  
  @override
  String toString() => 'BlossomUploadException: $message';
}

// State notifier for upload progress
class UploadState {
  final bool isUploading;
  final bool isCompressing;
  final double progress;
  final double compressionProgress;
  final String? status;
  final String? error;
  final UploadResult? result;
  
  UploadState({
    this.isUploading = false,
    this.isCompressing = false,
    this.progress = 0.0,
    this.compressionProgress = 0.0,
    this.status,
    this.error,
    this.result,
  });
  
  UploadState copyWith({
    bool? isUploading,
    bool? isCompressing,
    double? progress,
    double? compressionProgress,
    String? status,
    String? error,
    UploadResult? result,
  }) {
    return UploadState(
      isUploading: isUploading ?? this.isUploading,
      isCompressing: isCompressing ?? this.isCompressing,
      progress: progress ?? this.progress,
      compressionProgress: compressionProgress ?? this.compressionProgress,
      status: status ?? this.status,
      error: error ?? this.error,
      result: result ?? this.result,
    );
  }
}

class UploadNotifier extends StateNotifier<UploadState> {
  final BlossomUploader uploader;
  final Signer signer;
  
  UploadNotifier({required this.uploader, required this.signer}) 
      : super(UploadState());
  
  Future<void> uploadVideo(File videoFile) async {
    state = state.copyWith(
      isCompressing: true,
      isUploading: false,
      progress: 0.0,
      compressionProgress: 0.0,
      status: 'Preparing video...',
      error: null,
      result: null,
    );
    
    try {
      File? fileToUpload = videoFile;
      
      // Check if video needs compression
      final originalSize = await videoFile.length();
      final mimeType = lookupMimeType(videoFile.path);
      
      if (mimeType?.startsWith('video/') == true && originalSize > 50 * 1024 * 1024) { // 50MB threshold
        // Compress video
        final compressionService = VideoCompressionService.instance;
        final quality = compressionService.getOptimalQuality(originalSize);
        
        state = state.copyWith(
          status: 'Compressing video (${quality.displayName})...',
        );
        
        final compressedFile = await compressionService.compressVideo(
          videoFile,
          quality: quality,
          onProgress: (progress) {
            state = state.copyWith(
              compressionProgress: progress,
              status: 'Compressing video... ${(progress * 100).toInt()}%',
            );
          },
          onStatusChange: (status) {
            state = state.copyWith(status: status);
          },
        );
        
        if (compressedFile != null) {
          fileToUpload = compressedFile;
          final compressedSize = await compressedFile.length();
          final reduction = ((originalSize - compressedSize) / originalSize * 100);
          state = state.copyWith(
            isCompressing: false,
            compressionProgress: 1.0,
            status: 'Compression complete (${reduction.toStringAsFixed(1)}% reduction)',
          );
        }
      } else {
        // No compression needed
        state = state.copyWith(
          isCompressing: false,
          compressionProgress: 1.0,
          status: 'No compression needed',
        );
      }
      
      // Start upload
      state = state.copyWith(
        isUploading: true,
        status: 'Starting upload...',
      );
      
      final result = await uploader.uploadFile(
        fileToUpload,
        signer: signer,
        onProgress: (progress) {
          state = state.copyWith(
            progress: progress,
            status: 'Uploading... ${(progress * 100).toInt()}%',
          );
        },
      );
      
      state = state.copyWith(
        isUploading: false,
        progress: 1.0,
        status: 'Upload complete!',
        result: result,
      );
      
      // Clean up compressed file if it was created
      if (fileToUpload != videoFile) {
        try {
          await fileToUpload.delete();
        } catch (e) {
          // Ignore cleanup errors
        }
      }
      
    } catch (e) {
      state = state.copyWith(
        isUploading: false,
        isCompressing: false,
        error: e.toString(),
        status: 'Failed: ${e.toString()}',
      );
    }
  }
  
  void reset() {
    state = UploadState();
  }
}

final uploadNotifierProvider = StateNotifierProvider.autoDispose<UploadNotifier, UploadState>((ref) {
  final uploader = ref.watch(blossomUploaderProvider);
  final signer = ref.watch(Signer.activeSignerProvider);
  if (signer == null) {
    throw Exception('No active signer found');
  }
  return UploadNotifier(uploader: uploader, signer: signer);
});