import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:models/models.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:go_router/go_router.dart';
import 'package:vlogstr/widgets/common/profile_avatar.dart';
import 'package:vlogstr/providers/auth_provider.dart';
import 'package:vlogstr/utils/extensions.dart';
import 'profile_edit_dialog.dart';

class DashboardScreen extends HookConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedTab = useState(0);
    
    // Get authentication state
    final currentUserPubkey = ref.watch(currentUserPubkeyProvider);
    final currentUserProfile = ref.watch(currentUserProfileProvider);
    final currentUserContactList = ref.watch(currentUserContactListProvider);
    final amberSigner = ref.read(amberSignerProvider);

    // Query user's videos (both regular and short-form videos)
    final userVideosState = currentUserPubkey != null 
        ? ref.watch(
            queryKinds(
              kinds: {21, 22}, // Video (21) and ShortFormPortraitVideo (22)
              authors: {currentUserPubkey},
              limit: 20,
              source: LocalAndRemoteSource(stream: true, background: true),
            ),
          )
        : StorageData<Model>(const []);

    // Calculate stats
    final totalLikes = switch (userVideosState) {
      StorageData(:final models) => models.fold<int>(0, (sum, model) {
        if (model is Video) return sum + model.reactions.length;
        if (model is ShortFormPortraitVideo) return sum + model.reactions.length;
        return sum;
      }),
      _ => 0,
    };
    
    final followingCount = currentUserContactList.when(
      data: (contactList) => contactList?.followingPubkeys.length ?? 0,
      loading: () => 0,
      error: (_, __) => 0,
    );

    // Show sign-in prompt if not authenticated
    if (currentUserPubkey == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            'Dashboard',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.dashboard_outlined,
                size: 80,
                color: Colors.grey,
              ),
              const SizedBox(height: 24),
              Text(
                'Sign in to view your dashboard',
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Track your videos, followers, and engagement',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Colors.grey[600],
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
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Dashboard',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {
              // Analytics
            },
            icon: const Icon(Icons.analytics_outlined),
          ),
          IconButton(
            onPressed: () {
              // Notifications
            },
            icon: const Icon(Icons.notifications_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          // Profile summary
          Container(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ProfileAvatar(
                  profile: currentUserProfile,
                  radius: 30,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        currentUserProfile?.name ?? 'Your Profile',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '@${currentUserPubkey.substring(0, 8)}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                ElevatedButton(
                  onPressed: () => _showProfileEditDialog(context, ref, currentUserProfile),
                  child: const Text('Edit'),
                ),
              ],
            ),
          ),

          const Divider(),

          // Stats row
          Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _StatItem(
                  label: 'Videos',
                  value: switch (userVideosState) {
                    StorageData(:final models) => '${models.length}',
                    _ => '0',
                  },
                ),
                _StatItem(
                  label: 'Followers',
                  value: '0', // TODO: Query followers (would need to implement follower tracking)
                ),
                _StatItem(
                  label: 'Following',
                  value: '$followingCount',
                ),
                _StatItem(
                  label: 'Likes',
                  value: '$totalLikes',
                ),
              ],
            ),
          ),

          const Divider(),

          // Tab bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                _TabButton(
                  label: 'My Videos',
                  isSelected: selectedTab.value == 0,
                  onTap: () => selectedTab.value = 0,
                ),
                const SizedBox(width: 16),
                _TabButton(
                  label: 'Drafts',
                  isSelected: selectedTab.value == 1,
                  onTap: () => selectedTab.value = 1,
                ),
                const SizedBox(width: 16),
                _TabButton(
                  label: 'Liked',
                  isSelected: selectedTab.value == 2,
                  onTap: () => selectedTab.value = 2,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Content area
          Expanded(
            child: switch (selectedTab.value) {
              0 => _MyVideosTab(userVideosState),
              1 => _DraftsTab(),
              2 => _LikedTab(),
              _ => Container(),
            },
          ),
        ],
      ),
    );
  }

  void _showProfileEditDialog(BuildContext context, WidgetRef ref, Profile? currentProfile) {
    showDialog(
      context: context,
      builder: (context) => ProfileEditDialog(profile: currentProfile),
    );
  }
}

class _StatItem extends StatelessWidget {
  final String label;
  final String value;

  const _StatItem({
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: isSelected 
                  ? Theme.of(context).colorScheme.primary 
                  : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: isSelected 
                ? Theme.of(context).colorScheme.primary 
                : Colors.grey[600],
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ),
    );
  }
}

class _MyVideosTab extends StatelessWidget {
  final StorageState videosState;

  const _MyVideosTab(this.videosState);

  @override
  Widget build(BuildContext context) {
    return switch (videosState) {
      StorageLoading() => const Center(child: CircularProgressIndicator()),
      StorageError(:final exception) => Center(
          child: Text('Error: $exception'),
        ),
      InternalStorageData() => const Center(child: CircularProgressIndicator()),
      StorageData(:final models) when models.isEmpty => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.videocam_outlined,
                size: 64,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              Text(
                'No videos yet',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              Text(
                'Start creating your first video!',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      StorageData(:final models) => GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 9 / 16,
          ),
          itemCount: models.length,
          itemBuilder: (context, index) {
            final model = models[index];
            return _VideoThumbnail(model: model);
          },
        ),
    };
  }
}

class _DraftsTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.drafts_outlined,
            size: 64,
            color: Colors.grey,
          ),
          SizedBox(height: 16),
          Text('No drafts'),
        ],
      ),
    );
  }
}

class _LikedTab extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.favorite_outline,
            size: 64,
            color: Colors.grey,
          ),
          SizedBox(height: 16),
          Text('No liked videos'),
        ],
      ),
    );
  }
}

class _VideoThumbnail extends HookConsumerWidget {
  final dynamic model; // Can be Video or ShortFormPortraitVideo

  const _VideoThumbnail({required this.model});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Extract common properties from both video types
    final String? thumbnailUrl = model is Video 
        ? (model as Video).thumbnailUrl 
        : (model as ShortFormPortraitVideo).thumbnailUrl;
    final String id = model.id;
    final int reactionsCount = model is Video 
        ? (model as Video).reactions.length 
        : (model as ShortFormPortraitVideo).reactions.length;

    return GestureDetector(
      onTap: () {
        // Navigate to video details
        context.push('/video/$id');
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[200],
          borderRadius: BorderRadius.circular(8),
        ),
        child: Stack(
          children: [
            // Thumbnail image
            if (thumbnailUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.network(
                  thumbnailUrl,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: Colors.grey[300],
                    child: const Icon(
                      Icons.broken_image,
                      color: Colors.grey,
                    ),
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.play_arrow,
                  color: Colors.grey,
                  size: 32,
                ),
              ),

            // Play overlay
            const Positioned.fill(
              child: Center(
                child: Icon(
                  Icons.play_arrow,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ),

            // Stats overlay
            Positioned(
              bottom: 4,
              left: 4,
              child: Row(
                children: [
                  const Icon(
                    Icons.favorite,
                    color: Colors.white,
                    size: 12,
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '$reactionsCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),

            // Delete menu button
            Positioned(
              top: 4,
              right: 4,
              child: PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'delete') {
                    _showDeleteConfirmation(context, ref);
                  } else if (value == 'share') {
                    _shareToNostr(context);
                  }
                },
                icon: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.more_vert,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                itemBuilder: (context) => [
                  const PopupMenuItem<String>(
                    value: 'share',
                    child: Row(
                      children: [
                        Icon(Icons.share, color: Colors.blue, size: 20),
                        SizedBox(width: 8),
                        Text('Share to Nostr'),
                      ],
                    ),
                  ),
                  const PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete, color: Colors.red, size: 20),
                        SizedBox(width: 8),
                        Text('Delete'),
                      ],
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

  void _shareToNostr(BuildContext context) {
    // Navigate to note composer with video information
    context.push('/compose-note', extra: {
      'videoModel': model,
    });
  }

  void _showDeleteConfirmation(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Video'),
          content: const Text('Are you sure you want to delete this video? This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            AsyncButtonBuilder(
              onPressed: () => _deleteVideo(context, ref),
              child: const Text('Delete'),
              builder: (context, child, callback, buttonState) {
                return TextButton(
                  onPressed: buttonState.maybeWhen(
                    loading: () => null,
                    orElse: () => callback,
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.red,
                  ),
                  child: buttonState.maybeWhen(
                    loading: () => const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.red,
                      ),
                    ),
                    orElse: () => child,
                  ),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteVideo(BuildContext context, WidgetRef ref) async {
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        throw Exception('No signer available');
      }

      // Create a deletion event (kind 5) referencing the video
      final deletion = PartialEventDeletionRequest(
        reason: 'Deleted by user',
        deletedEventIds: {model.id},
      );
      
      final signedDeletion = await deletion.signWith(signer);
      
      // Save and publish the deletion event
      await ref.storage.save({signedDeletion});
      await ref.storage.publish({signedDeletion});

      if (context.mounted) {
        Navigator.of(context).pop(); // Close dialog
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Video deleted successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop(); // Close dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete video: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}