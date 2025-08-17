import 'dart:async';
import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:go_router/go_router.dart';
import 'package:fluttertoast/fluttertoast.dart';

class CameraRecordingScreen extends HookConsumerWidget {
  const CameraRecordingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cameraController = useState<CameraController?>(null);
    final isRecording = useState(false);
    final isPaused = useState(false);
    final recordingTime = useState(0);
    final isInitialized = useState(false);
    final permissionGranted = useState(false);
    final currentCameraIndex = useState(0);

    useEffect(() {
      _initializeCamera(cameraController, isInitialized, permissionGranted, currentCameraIndex.value);
      return () {
        cameraController.value?.dispose();
      };
    }, []);

    useEffect(() {
      Timer? timer;
      if (isRecording.value && !isPaused.value) {
        timer = Timer.periodic(const Duration(seconds: 1), (timer) {
          recordingTime.value++;
          // 5 minute max recording time
          if (recordingTime.value >= 300) {
            _stopRecording(cameraController.value, isRecording, isPaused, recordingTime, context);
            timer.cancel();
          }
        });
      }
      return () => timer?.cancel();
    }, [isRecording.value, isPaused.value]);

    if (!permissionGranted.value) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text('Camera Permission'),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.camera_alt_outlined,
                size: 64,
                color: Colors.grey[600],
              ),
              const SizedBox(height: 24),
              Text(
                'Camera Access Required',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'This app needs camera access to record videos',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[400],
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () async {
                  final status = await Permission.camera.request();
                  if (status.isGranted) {
                    permissionGranted.value = true;
                    _initializeCamera(cameraController, isInitialized, permissionGranted, currentCameraIndex.value);
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Grant Permission'),
              ),
            ],
          ),
        ),
      );
    }

    if (!isInitialized.value || cameraController.value == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          title: const Text('Camera'),
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
        ),
        body: const Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          // Camera preview
          Positioned.fill(
            child: CameraPreview(cameraController.value!),
          ),
          
          // Top controls
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Close button
                IconButton(
                  onPressed: () => context.pop(),
                  icon: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
                
                // Recording timer
                if (isRecording.value)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: isPaused.value ? Colors.orange : Colors.red,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          isPaused.value 
                              ? 'PAUSED ${_formatTime(recordingTime.value)}'
                              : 'REC ${_formatTime(recordingTime.value)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                
                // Switch camera button
                IconButton(
                  onPressed: () => _switchCamera(cameraController, isInitialized, currentCameraIndex, permissionGranted),
                  icon: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Icon(
                      Icons.flip_camera_ios,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom controls
          Positioned(
            bottom: MediaQuery.of(context).padding.bottom + 32,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Pause/Resume button (only visible when recording)
                if (isRecording.value)
                  IconButton(
                    onPressed: () {
                      if (isPaused.value) {
                        _resumeRecording(cameraController.value, isPaused);
                      } else {
                        _pauseRecording(cameraController.value, isPaused);
                      }
                    },
                    icon: Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Icon(
                        isPaused.value ? Icons.play_arrow : Icons.pause,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                  )
                else
                  const SizedBox(width: 56), // Placeholder to maintain spacing
                
                // Record button
                GestureDetector(
                  onTap: () {
                    if (isRecording.value) {
                      _stopRecording(cameraController.value, isRecording, isPaused, recordingTime, context);
                    } else {
                      _startRecording(cameraController.value, isRecording, isPaused, recordingTime);
                    }
                  },
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.transparent,
                      border: Border.all(
                        color: Colors.white,
                        width: 4,
                      ),
                    ),
                    child: Center(
                      child: Container(
                        width: isRecording.value ? 32 : 64,
                        height: isRecording.value ? 32 : 64,
                        decoration: BoxDecoration(
                          color: Colors.red,
                          borderRadius: BorderRadius.circular(
                            isRecording.value ? 6 : 32,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                
                // Gallery button
                IconButton(
                  onPressed: isRecording.value ? null : () {
                    // TODO: Open gallery picker
                    context.pop();
                  },
                  icon: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isRecording.value 
                          ? Colors.grey.withValues(alpha: 0.3)
                          : Colors.black.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Icon(
                      Icons.photo_library,
                      color: isRecording.value ? Colors.grey : Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(int seconds) {
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return '${minutes.toString().padLeft(2, '0')}:${remainingSeconds.toString().padLeft(2, '0')}';
  }

  Future<void> _initializeCamera(
    ValueNotifier<CameraController?> cameraController,
    ValueNotifier<bool> isInitialized,
    ValueNotifier<bool> permissionGranted,
    int cameraIndex,
  ) async {
    try {
      // Check permission first
      final status = await Permission.camera.status;
      if (!status.isGranted) {
        permissionGranted.value = false;
        return;
      }
      permissionGranted.value = true;

      // Get available cameras
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        debugPrint('No cameras available');
        return;
      }

      // Use specified camera index, fallback to back camera, then first camera
      late CameraDescription camera;
      if (cameraIndex < cameras.length) {
        camera = cameras[cameraIndex];
      } else {
        camera = cameras.firstWhere(
          (camera) => camera.lensDirection == CameraLensDirection.back,
          orElse: () => cameras.first,
        );
      }

      // Dispose existing controller
      await cameraController.value?.dispose();

      final controller = CameraController(
        camera,
        ResolutionPreset.high,
        enableAudio: true,
      );

      await controller.initialize();
      cameraController.value = controller;
      isInitialized.value = true;
      
      debugPrint('Camera initialized: ${camera.name}');
    } catch (e) {
      debugPrint('Camera initialization error: $e');
      isInitialized.value = false;
    }
  }

  Future<void> _startRecording(
    CameraController? controller,
    ValueNotifier<bool> isRecording,
    ValueNotifier<bool> isPaused,
    ValueNotifier<int> recordingTime,
  ) async {
    if (controller == null || !controller.value.isInitialized) {
      debugPrint('Camera not initialized');
      return;
    }

    try {
      await controller.startVideoRecording();
      isRecording.value = true;
      isPaused.value = false;
      recordingTime.value = 0;
      debugPrint('Recording started');
    } catch (e) {
      debugPrint('Error starting recording: $e');
      Fluttertoast.showToast(
        msg: 'Failed to start recording: $e',
        backgroundColor: Colors.red,
      );
    }
  }

  Future<void> _pauseRecording(
    CameraController? controller,
    ValueNotifier<bool> isPaused,
  ) async {
    if (controller == null || !controller.value.isRecordingVideo) return;

    try {
      await controller.pauseVideoRecording();
      isPaused.value = true;
      debugPrint('Recording paused');
    } catch (e) {
      debugPrint('Error pausing recording: $e');
    }
  }

  Future<void> _resumeRecording(
    CameraController? controller,
    ValueNotifier<bool> isPaused,
  ) async {
    if (controller == null || !controller.value.isRecordingPaused) return;

    try {
      await controller.resumeVideoRecording();
      isPaused.value = false;
      debugPrint('Recording resumed');
    } catch (e) {
      debugPrint('Error resuming recording: $e');
    }
  }

  Future<void> _stopRecording(
    CameraController? controller,
    ValueNotifier<bool> isRecording,
    ValueNotifier<bool> isPaused,
    ValueNotifier<int> recordingTime,
    BuildContext context,
  ) async {
    if (controller == null || !isRecording.value) return;

    try {
      final videoFile = await controller.stopVideoRecording();
      isRecording.value = false;
      isPaused.value = false;
      recordingTime.value = 0;
      
      debugPrint('Recording stopped: ${videoFile.path}');
      
      // Convert to proper MP4 file with correct extension if needed
      final mp4File = await _ensureMp4Format(File(videoFile.path));
      
      // Return the recorded video file path
      if (context.mounted) {
        context.pop(mp4File);
      }
    } catch (e) {
      debugPrint('Error stopping recording: $e');
      Fluttertoast.showToast(
        msg: 'Failed to stop recording: $e',
        backgroundColor: Colors.red,
      );
    }
  }

  /// Ensures the video file has proper MP4 extension and format
  Future<File> _ensureMp4Format(File originalFile) async {
    try {
      // Check if file already has .mp4 extension
      if (originalFile.path.toLowerCase().endsWith('.mp4')) {
        return originalFile;
      }
      
      // Create new file path with .mp4 extension
      final directory = originalFile.parent;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final mp4Path = '${directory.path}/video_$timestamp.mp4';
      
      // Copy file to new location with proper extension
      final mp4File = await originalFile.copy(mp4Path);
      
      // Delete original file if copy was successful
      try {
        await originalFile.delete();
      } catch (e) {
        debugPrint('Warning: Could not delete original file: $e');
      }
      
      debugPrint('Converted video to MP4: ${mp4File.path}');
      return mp4File;
      
    } catch (e) {
      debugPrint('Error converting to MP4: $e');
      // Return original file if conversion fails
      return originalFile;
    }
  }

  Future<void> _switchCamera(
    ValueNotifier<CameraController?> cameraController,
    ValueNotifier<bool> isInitialized,
    ValueNotifier<int> currentCameraIndex,
    ValueNotifier<bool> permissionGranted,
  ) async {
    try {
      final cameras = await availableCameras();
      if (cameras.length < 2) {
        debugPrint('Only one camera available');
        return;
      }

      // Switch to next camera
      currentCameraIndex.value = (currentCameraIndex.value + 1) % cameras.length;
      
      // Reinitialize with new camera
      isInitialized.value = false;
      await _initializeCamera(cameraController, isInitialized, permissionGranted, currentCameraIndex.value);
      
      debugPrint('Switched to camera: ${currentCameraIndex.value}');
    } catch (e) {
      debugPrint('Error switching camera: $e');
    }
  }
}