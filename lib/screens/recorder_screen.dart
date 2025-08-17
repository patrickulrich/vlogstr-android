import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';
import '../providers/blossom_upload_provider.dart';
import '../providers/auth_provider.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'camera_recording_screen.dart';

class RecorderScreen extends HookConsumerWidget {
  const RecorderScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedVideo = useState<File?>(null);
    final videoController = useState<VideoPlayerController?>(null);
    
    // Check authentication status
    final currentUserPubkey = ref.watch(currentUserPubkeyProvider);
    final amberSigner = ref.read(amberSignerProvider);
    
    // Only watch upload providers if authenticated
    final uploadState = currentUserPubkey != null 
        ? ref.watch(uploadNotifierProvider)
        : UploadState();
    final uploadNotifier = currentUserPubkey != null 
        ? ref.read(uploadNotifierProvider.notifier)
        : null;

    // Initialize video controller when video changes
    useEffect(() {
      if (selectedVideo.value != null) {
        final file = selectedVideo.value!;
        if (file.existsSync()) {
          videoController.value?.dispose();
          final controller = VideoPlayerController.file(file);
          controller.initialize().then((_) {
            videoController.value = controller;
          }).catchError((error) {
            debugPrint('Error initializing video controller: $error');
          });
        }
      } else {
        videoController.value?.dispose();
        videoController.value = null;
      }
      
      return () {
        videoController.value?.dispose();
      };
    }, [selectedVideo.value]);

    Future<void> pickVideoFromGallery() async {
      try {
        final ImagePicker picker = ImagePicker();
        final XFile? video = await picker.pickVideo(
          source: ImageSource.gallery,
          maxDuration: const Duration(minutes: 10),
        );
        
        if (video != null) {
          selectedVideo.value = File(video.path);
        }
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to pick video: $e',
          backgroundColor: Colors.red,
        );
      }
    }

    Future<void> recordVideo() async {
      try {
        // Navigate to in-app camera recording screen
        final result = await Navigator.of(context).push<File>(
          MaterialPageRoute(
            builder: (context) => const CameraRecordingScreen(),
          ),
        );
        
        if (result != null) {
          selectedVideo.value = result;
        }
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to record video: $e',
          backgroundColor: Colors.red,
        );
      }
    }

    Future<void> publishVideo() async {
      if (selectedVideo.value == null) return;

      // Check if user is authenticated
      if (currentUserPubkey == null) {
        try {
          await amberSigner.signIn();
          // If sign-in successful, the provider will be re-watched automatically
          return;
        } catch (e) {
          Fluttertoast.showToast(
            msg: 'Please sign in with Amber to publish videos',
            backgroundColor: Colors.orange,
          );
          return;
        }
      }

      if (uploadNotifier == null) {
        Fluttertoast.showToast(
          msg: 'Upload service not available',
          backgroundColor: Colors.red,
        );
        return;
      }

      try {
        // Upload to Blossom
        await uploadNotifier.uploadVideo(selectedVideo.value!);
        
        if (uploadState.result != null && context.mounted) {
          // Navigate to video details screen for title/description
          context.go('/video-publish', extra: {
            'uploadResult': uploadState.result,
            'videoFile': selectedVideo.value!,
          });
        }
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to publish video: $e',
          backgroundColor: Colors.red,
        );
      }
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          selectedVideo.value == null ? 'Create Video' : 'Preview Video',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          if (selectedVideo.value != null)
            IconButton(
              onPressed: () async {
                selectedVideo.value = null;
                uploadNotifier?.reset();
              },
              icon: const Icon(Icons.close, color: Colors.white),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Video preview area
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[900],
                  borderRadius: BorderRadius.circular(16),
                ),
                margin: const EdgeInsets.all(16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: selectedVideo.value == null
                    ? // No video selected - show selection options
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.videocam_outlined,
                              size: 64,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Select or record a video to get started',
                              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                                color: Colors.grey[400],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : // Video selected - show preview
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          if (videoController.value?.value.isInitialized == true)
                            AspectRatio(
                              aspectRatio: videoController.value!.value.aspectRatio,
                              child: VideoPlayer(videoController.value!),
                            )
                          else
                            const CircularProgressIndicator(),
                          
                          // Play/pause button
                          if (videoController.value?.value.isInitialized == true)
                            Positioned(
                              child: IconButton(
                                onPressed: () {
                                  final controller = videoController.value!;
                                  if (controller.value.isPlaying) {
                                    controller.pause();
                                  } else {
                                    controller.play();
                                  }
                                },
                                icon: Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.6),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    videoController.value!.value.isPlaying
                                        ? Icons.pause
                                        : Icons.play_arrow,
                                    color: Colors.white,
                                    size: 32,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                ),
              ),
            ),

            // Progress indicators (compression and upload)
            if (uploadState.isCompressing || uploadState.isUploading)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    // Compression progress
                    if (uploadState.isCompressing) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.compress,
                            color: Colors.orange,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Compressing',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Colors.orange,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: uploadState.compressionProgress,
                        backgroundColor: Colors.grey[800],
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.orange),
                      ),
                      const SizedBox(height: 16),
                    ],
                    
                    // Upload progress
                    if (uploadState.isUploading) ...[
                      Row(
                        children: [
                          Icon(
                            Icons.cloud_upload,
                            color: Theme.of(context).colorScheme.primary,
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Uploading',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: uploadState.progress,
                        backgroundColor: Colors.grey[800],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    
                    // Status text
                    Text(
                      uploadState.status ?? 'Processing...',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[400],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),

            // Error message (if upload failed)
            if (uploadState.error != null)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red, width: 1),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error, color: Colors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        uploadState.error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),

            // Controls
            Container(
              padding: const EdgeInsets.all(16),
              child: selectedVideo.value == null
                ? // No video selected - show selection buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      // Record button
                      _ActionButton(
                        onPressed: recordVideo,
                        icon: Icons.videocam,
                        label: 'Record',
                        isPrimary: true,
                      ),
                      // Gallery button
                      _ActionButton(
                        onPressed: pickVideoFromGallery,
                        icon: Icons.photo_library,
                        label: 'Gallery',
                        isPrimary: false,
                      ),
                    ],
                  )
                : // Video selected - show preview/publish buttons
                  Row(
                    children: [
                      // Select different video
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: pickVideoFromGallery,
                          icon: const Icon(Icons.photo_library),
                          label: const Text('Change'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Publish button
                      Expanded(
                        flex: 2,
                        child: AsyncButtonBuilder(
                          onPressed: (uploadState.isUploading || uploadState.isCompressing) ? null : publishVideo,
                          child: Text(uploadState.isCompressing 
                              ? 'Compressing...' 
                              : uploadState.isUploading 
                                  ? 'Uploading...' 
                                  : 'Publish'),
                          builder: (context, child, callback, _) {
                            return FilledButton.icon(
                              onPressed: callback,
                              icon: (uploadState.isUploading || uploadState.isCompressing)
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                      ),
                                    )
                                  : const Icon(Icons.publish),
                              label: child,
                            );
                          },
                        ),
                      ),
                    ],
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final VoidCallback onPressed;
  final IconData icon;
  final String label;
  final bool isPrimary;

  const _ActionButton({
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.isPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: isPrimary 
                ? Theme.of(context).colorScheme.primary
                : Colors.transparent,
            shape: BoxShape.circle,
            border: Border.all(
              color: isPrimary 
                  ? Theme.of(context).colorScheme.primary
                  : Colors.white,
              width: 2,
            ),
          ),
          child: IconButton(
            onPressed: onPressed,
            icon: Icon(
              icon,
              color: isPrimary ? Colors.white : Colors.white,
              size: 32,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}