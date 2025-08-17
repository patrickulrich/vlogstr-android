import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:models/models.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:vlogstr/widgets/video_player_widget.dart';
import 'package:vlogstr/providers/auth_provider.dart';

class HomeScreen extends HookConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pageController = usePageController();
    final currentIndex = useState(0);
    
    // Get authentication state
    final currentUserPubkey = ref.watch(currentUserPubkeyProvider);
    final amberSigner = ref.read(amberSignerProvider);

    // Show sign-in prompt if not authenticated
    if (currentUserPubkey == null) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.video_library_outlined,
                  color: Colors.white,
                  size: 80,
                ),
                const SizedBox(height: 24),
                Text(
                  'Welcome to Vlogstr',
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Sign in to see videos from people you follow',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white70,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 32),
                AsyncButtonBuilder(
                  child: const Text('Sign In with Amber'),
                  onPressed: () async {
                    try {
                      await amberSigner.signIn();
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('Sign-in failed: Please install Amber app'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  builder: (context, child, callback, buttonState) {
                    return FilledButton(
                      onPressed: buttonState.maybeWhen(
                        loading: () => null,
                        orElse: () => callback,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: Theme.of(context).colorScheme.primary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 32,
                          vertical: 16,
                        ),
                      ),
                      child: buttonState.maybeWhen(
                        loading: () => const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                        orElse: () => child,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Only execute video queries when authenticated and following list is loaded
    final contactListAsync = ref.watch(currentUserContactListProvider);
    final followingPubkeys = ref.watch(followingPubkeysProvider);
    
    // Show loading while contact list is being fetched
    if (contactListAsync.isLoading) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 16),
                Text(
                  'Loading your following list...',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    
    // Only query for videos if we have people to follow
    final videosState = followingPubkeys.isNotEmpty ? ref.watch(
      query<ShortFormPortraitVideo>(
        authors: followingPubkeys,
        limit: 50,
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
    ) : StorageData<ShortFormPortraitVideo>(const []);

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: switch (videosState) {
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
                    followingPubkeys.isEmpty 
                        ? 'No one followed yet'
                        : 'No videos from followed users',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    followingPubkeys.isEmpty
                        ? 'Follow some users to see their videos here'
                        : 'Check the Discover tab for more videos',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white70,
                    ),
                    textAlign: TextAlign.center,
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
                  tabIndex: 0, // Home tab
                );
              },
            ),
        },
      ),
    );
  }
}