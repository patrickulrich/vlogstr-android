import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:models/models.dart';
import 'package:vlogstr/widgets/common/profile_avatar.dart';
import 'package:vlogstr/widgets/common/note_parser.dart';
import 'package:vlogstr/widgets/video_player_widget.dart' as main_video;
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';

class ProfileScreen extends HookConsumerWidget {
  final String pubkey;

  const ProfileScreen({
    super.key,
    required this.pubkey,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentVideoIndex = useState<int?>(null);
    
    // Load the user's profile
    final profileState = ref.watch(
      query<Profile>(
        authors: {pubkey},
        limit: 1,
        source: LocalAndRemoteSource(stream: true, background: false),
      ),
    );

    // Load the user's videos
    final videosState = ref.watch(
      query<ShortFormPortraitVideo>(
        authors: {pubkey},
        source: LocalAndRemoteSource(stream: true, background: true),
        and: (video) => {
          video.author,
          video.reactions,
          video.zaps,
          video.comments,
        },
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
          'Profile',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              // Share profile functionality
              _shareProfile(context, pubkey);
            },
            icon: const Icon(Icons.share, color: Colors.white),
          ),
        ],
      ),
      body: switch ((profileState, videosState)) {
        (StorageLoading(), _) || (_, StorageLoading()) => const Center(
            child: CircularProgressIndicator(color: Colors.white),
          ),
        (StorageError(:final exception), _) || (_, StorageError(:final exception)) => Center(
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
                  'Failed to load profile',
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
              ],
            ),
          ),
        (StorageData(:final models), StorageData(models: final videos)) => 
          currentVideoIndex.value != null && videos.isNotEmpty
            ? _buildFullScreenVideo(context, videos, currentVideoIndex.value!, currentVideoIndex)
            : _buildProfileView(context, ref, models.firstOrNull, videos, currentVideoIndex),
      },
    );
  }

  Widget _buildProfileView(
    BuildContext context, 
    WidgetRef ref, 
    Profile? profile, 
    List<ShortFormPortraitVideo> videos,
    ValueNotifier<int?> currentVideoIndex,
  ) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Profile header
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Profile avatar
                ProfileAvatar(
                  profile: profile,
                  radius: 50,
                ),
                const SizedBox(height: 16),
                
                // Display name
                Text(
                  profile?.name ?? 'Anonymous',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                
                // Username
                if (profile?.name != null)
                  Text(
                    '@${profile!.name}',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white70,
                    ),
                  ),
                const SizedBox(height: 16),
                
                // Bio/About
                if (profile?.about != null && profile!.about!.isNotEmpty)
                  NoteParser.parse(
                    context,
                    profile.about!,
                    textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                    ),
                    onNostrEntity: (entity) => NostrEntityWidget(
                      entity: entity,
                      colorPair: [Colors.white, Colors.white70],
                      onProfileTap: (pubkey) => context.push('/user/$pubkey'),
                      onHashtagTap: (hashtag) {
                        // Navigate to hashtag - could implement later
                      },
                    ),
                    onHashtagTap: (hashtag) {
                      // Navigate to hashtag - could implement later
                    },
                    onProfileTap: (pubkey) => context.push('/user/$pubkey'),
                  ),
                const SizedBox(height: 20),
                
                // Stats row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _buildStatColumn(
                      context,
                      '${videos.length}',
                      'Videos',
                    ),
                    _buildStatColumn(
                      context,
                      '${_getTotalLikes(videos)}',
                      'Likes',
                    ),
                    _buildStatColumn(
                      context,
                      '${_getTotalZaps(videos)}',
                      'Zaps',
                    ),
                  ],
                ),
              ],
            ),
          ),
          
          const Divider(color: Colors.white24),
          
          // Videos section
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Videos',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 16),
                
                if (videos.isEmpty)
                  Center(
                    child: Column(
                      children: [
                        const SizedBox(height: 40),
                        Icon(
                          Icons.video_library_outlined,
                          size: 64,
                          color: Colors.white38,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'No videos yet',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Colors.white70,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 9 / 16, // Portrait video aspect ratio
                      crossAxisSpacing: 2,
                      mainAxisSpacing: 2,
                    ),
                    itemCount: videos.length,
                    itemBuilder: (context, index) {
                      final video = videos[index];
                      return _buildVideoThumbnail(context, video, index, currentVideoIndex);
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildStatColumn(BuildContext context, String value, String label) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Colors.white70,
          ),
        ),
      ],
    );
  }
  
  Widget _buildVideoThumbnail(
    BuildContext context, 
    ShortFormPortraitVideo video, 
    int index,
    ValueNotifier<int?> currentVideoIndex,
  ) {
    return GestureDetector(
      onTap: () {
        currentVideoIndex.value = index;
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[900],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Video thumbnail
            if (video.thumbnailUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: CachedNetworkImage(
                  imageUrl: video.thumbnailUrl!,
                  fit: BoxFit.cover,
                  placeholder: (context, url) => Container(
                    color: Colors.grey[800],
                    child: const Center(
                      child: CircularProgressIndicator(
                        color: Colors.white38,
                        strokeWidth: 2,
                      ),
                    ),
                  ),
                  errorWidget: (context, error, stackTrace) => Container(
                    color: Colors.grey[800],
                    child: const Icon(
                      Icons.video_library_outlined,
                      color: Colors.white38,
                      size: 32,
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[800],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Center(
                  child: Icon(
                    Icons.play_circle_outline,
                    color: Colors.white38,
                    size: 32,
                  ),
                ),
              ),
            
            // Play icon overlay
            const Center(
              child: Icon(
                Icons.play_circle_outline,
                color: Colors.white,
                size: 32,
              ),
            ),
            
            // Stats overlay
            Positioned(
              bottom: 4,
              left: 4,
              right: 4,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (video.reactions.isNotEmpty)
                    Row(
                      children: [
                        const Icon(
                          Icons.favorite,
                          color: Colors.red,
                          size: 12,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${video.reactions.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            shadows: [
                              Shadow(
                                offset: Offset(0, 1),
                                blurRadius: 2,
                                color: Colors.black,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  if (video.comments.isNotEmpty)
                    Row(
                      children: [
                        const Icon(
                          Icons.comment,
                          color: Colors.white,
                          size: 12,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          '${video.comments.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            shadows: [
                              Shadow(
                                offset: Offset(0, 1),
                                blurRadius: 2,
                                color: Colors.black,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildFullScreenVideo(
    BuildContext context,
    List<ShortFormPortraitVideo> videos,
    int currentIndex,
    ValueNotifier<int?> currentVideoIndex,
  ) {
    return Stack(
      children: [
        // Full screen video player with swipe support
        PageView.builder(
          scrollDirection: Axis.vertical,
          controller: PageController(initialPage: currentIndex),
          onPageChanged: (index) {
            currentVideoIndex.value = index;
          },
          itemCount: videos.length,
          itemBuilder: (context, index) {
            final video = videos[index];
            final isCurrentVideo = index == currentVideoIndex.value;
            
            return main_video.VideoPlayerWidget(
              video: video,
              autoPlay: isCurrentVideo,
              muted: false,
              isCurrentVideo: isCurrentVideo,
            );
          },
        ),
        
        // Back button
        Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          left: 16,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: IconButton(
              onPressed: () {
                currentVideoIndex.value = null; // Go back to profile view
              },
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
          ),
        ),
        
        // Video counter
        Positioned(
          top: MediaQuery.of(context).padding.top + 10,
          right: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Text(
              '${currentIndex + 1} / ${videos.length}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  int _getTotalLikes(List<ShortFormPortraitVideo> videos) {
    return videos.fold(0, (sum, video) => sum + video.reactions.length);
  }
  
  int _getTotalZaps(List<ShortFormPortraitVideo> videos) {
    return videos.fold(0, (sum, video) => sum + video.zaps.length);
  }
  
  void _shareProfile(BuildContext context, String pubkey) {
    // Could implement profile sharing here
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Profile: npub${pubkey.substring(0, 10)}...'),
        backgroundColor: Colors.green,
      ),
    );
  }
}