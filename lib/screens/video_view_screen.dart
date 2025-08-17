import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:video_player/video_player.dart';
import 'package:models/models.dart';
import 'package:vlogstr/widgets/video_player_widget.dart';

class VideoViewScreen extends HookConsumerWidget {
  final String videoId;

  const VideoViewScreen({
    super.key,
    required this.videoId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Query for both video types (kinds 21 and 22)
    final videoState = ref.watch(
      queryKinds(
        kinds: {21, 22}, // Regular videos and short form videos
        ids: {videoId},
        limit: 1,
        source: LocalAndRemoteSource(stream: true, background: false),
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.arrow_back, color: Colors.white),
        ),
        title: Text(
          'Video',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: SafeArea(
        child: switch (videoState) {
          StorageLoading() => const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Colors.white),
                  SizedBox(height: 16),
                  Text(
                    'Loading video...',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          StorageError(:final exception) => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.error_outline,
                    color: Colors.white,
                    size: 64,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Failed to load video',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Error: $exception',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {
                      // Retry loading
                      ref.invalidate(queryKinds(
                        kinds: {21, 22},
                        ids: {videoId},
                        limit: 1,
                        source: LocalAndRemoteSource(stream: true, background: false),
                      ));
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          StorageData(:final models) when models.isEmpty => Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.video_library_outlined,
                    color: Colors.white,
                    size: 64,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Video not found',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'This video may have been deleted or the link is invalid',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Go Back'),
                  ),
                ],
              ),
            ),
          StorageData(:final models) => _buildVideoPlayer(models.first),
          InternalStorageData(:final models) => _buildVideoPlayer(models.first),
        },
      ),
    );
  }

  Widget _buildVideoPlayer(dynamic video) {
    // Handle both Video (kind 21) and ShortFormPortraitVideo (kind 22)
    if (video is ShortFormPortraitVideo) {
      return VideoPlayerWidget(
        video: video,
        autoPlay: true,
        muted: false,
        isCurrentVideo: true,
      );
    } else if (video is Video) {
      // For regular videos, use a basic video player since VideoPlayerWidget
      // is specifically for short form videos
      return _BasicVideoPlayer(video: video);
    } else {
      return const Center(
        child: Text(
          'Unsupported video type',
          style: TextStyle(color: Colors.white),
        ),
      );
    }
  }

}

class _BasicVideoPlayer extends HookConsumerWidget {
  final Video video;

  const _BasicVideoPlayer({required this.video});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videoController = useState<VideoPlayerController?>(null);
    final isLoading = useState(true);
    final hasError = useState(false);

    useEffect(() {
      if (video.videoUrl != null) {
        final controller = VideoPlayerController.networkUrl(Uri.parse(video.videoUrl!));
        videoController.value = controller;

        controller.initialize().then((_) {
          isLoading.value = false;
          controller.play(); // Auto-play for single video view
        }).catchError((error) {
          hasError.value = true;
          isLoading.value = false;
        });
      }

      return () {
        videoController.value?.dispose();
      };
    }, [video.videoUrl]);

    if (video.videoUrl == null) {
      return const Center(
        child: Text('Video URL not available', style: TextStyle(color: Colors.white)),
      );
    }

    return Stack(
      children: [
        // Video player
        if (videoController.value?.value.isInitialized == true && !hasError.value)
          GestureDetector(
            onTap: () {
              final controller = videoController.value!;
              if (controller.value.isPlaying) {
                controller.pause();
              } else {
                controller.play();
              }
            },
            child: Center(
              child: AspectRatio(
                aspectRatio: videoController.value!.value.aspectRatio,
                child: VideoPlayer(videoController.value!),
              ),
            ),
          )
        else if (hasError.value)
          const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, color: Colors.white, size: 48),
                SizedBox(height: 16),
                Text('Failed to load video', style: TextStyle(color: Colors.white)),
              ],
            ),
          )
        else
          const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),

        // Video info overlay
        Positioned(
          left: 16,
          right: 16,
          bottom: 80,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (video.title != null)
                Text(
                  video.title!,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              const SizedBox(height: 8),
              if (video.description.isNotEmpty)
                Text(
                  video.description,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
              if (video.hashtags.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: video.hashtags.map((tag) => Text(
                    '#$tag',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.blue[300],
                      fontWeight: FontWeight.bold,
                    ),
                  )).toList(),
                ),
              ],
            ],
          ),
        ),

        // Controls
        if (videoController.value?.value.isInitialized == true)
          Positioned(
            right: 16,
            bottom: 100,
            child: Column(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(25),
                  ),
                  child: IconButton(
                    onPressed: () {
                      final controller = videoController.value!;
                      final volume = controller.value.volume;
                      controller.setVolume(volume > 0 ? 0.0 : 1.0);
                    },
                    icon: Icon(
                      videoController.value!.value.volume > 0 
                          ? Icons.volume_up 
                          : Icons.volume_off,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),

      ],
    );
  }
}

