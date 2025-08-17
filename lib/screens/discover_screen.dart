import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:models/models.dart';
import 'package:vlogstr/widgets/video_player_widget.dart';

class DiscoverScreen extends HookConsumerWidget {
  const DiscoverScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageController = usePageController();
    final currentIndex = useState(0);
    
    // Always load videos for discovery, but only autoplay when tab is active
    final videosState = ref.watch(
      query<ShortFormPortraitVideo>(
        limit: 100,
        source: LocalAndRemoteSource(stream: true, background: true),
        and: (video) => {
          video.author,
          video.reactions,
          video.zaps,
          video.comments,
          // Load reaction authors for like detection
          ...video.reactions.toList().map((reaction) => reaction.author),
          // Load zap authors
          ...video.zaps.toList().map((zap) => zap.author),
          // Load comment authors
          ...video.comments.toList().map((comment) => comment.author),
        },
      ),
    );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Discover',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              // Search functionality
            },
            icon: const Icon(Icons.search, color: Colors.white),
          ),
        ],
      ),
      body: switch (videosState) {
        StorageLoading() => const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        StorageError(:final exception) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  color: Colors.white,
                  size: 48,
                ),
                const SizedBox(height: 16),
                Text(
                  'Error loading videos: $exception',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    // Retry logic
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
                  Icons.explore_outlined,
                  color: Colors.white,
                  size: 64,
                ),
                const SizedBox(height: 16),
                Text(
                  'No videos to discover',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Check back later for new content',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        StorageData(:final models) => PageView.builder(
            controller: pageController,
            scrollDirection: Axis.vertical,
            onPageChanged: (index) => currentIndex.value = index,
            itemCount: models.length,
            itemBuilder: (context, index) {
              final video = models[index];
              final isCurrentVideo = index == currentIndex.value;
              
              return VideoPlayerWidget(
                video: video,
                autoPlay: true,
                muted: false,
                isCurrentVideo: isCurrentVideo,
                tabIndex: 1, // Discover tab
              );
            },
          ),
      },
    );
  }
}