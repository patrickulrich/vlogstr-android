import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:chewie/chewie.dart';
import 'package:video_player/video_player.dart';
import 'package:models/models.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:vlogstr/widgets/common/profile_avatar.dart';
import 'package:vlogstr/widgets/common/note_parser.dart';
import 'package:vlogstr/screens/main_screen.dart';
import 'package:vlogstr/providers/auth_provider.dart';
import 'package:vlogstr/utils/extensions.dart';

class VideoPlayerWidget extends HookConsumerWidget {
  final ShortFormPortraitVideo video;
  final bool autoPlay;
  final bool muted;
  final bool isCurrentVideo;
  final int? tabIndex; // Which tab this video belongs to (0=Home, 1=Discover)

  const VideoPlayerWidget({
    super.key,
    required this.video,
    this.autoPlay = true,
    this.muted = false,
    this.isCurrentVideo = true,
    this.tabIndex,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videoController = useState<VideoPlayerController?>(null);
    final chewieController = useState<ChewieController?>(null);
    final isLoading = useState(true);
    final hasError = useState(false);
    final isMuted = useState(muted);
    final isManuallyPaused = useState(false); // Track manual pause state
    
    // Listen for tab switch to stop video
    final shouldStopVideo = ref.watch(stopVideoPlaybackProvider);
    final activeTabIndex = ref.watch(activeTabIndexProvider);
    
    // Check if this video's tab is currently active
    final isTabActive = tabIndex == null || activeTabIndex == tabIndex;
    
    // Simplified autoplay logic - play if allowed, current video, tab is active, and not manually paused
    final shouldAutoPlay = autoPlay && isCurrentVideo && isTabActive && !shouldStopVideo && !isManuallyPaused.value;
    

    useEffect(() {
      if (video.videoUrl != null) {
        final controller = VideoPlayerController.networkUrl(Uri.parse(video.videoUrl!));
        videoController.value = controller;

        controller.initialize().then((_) {
          final chewie = ChewieController(
            videoPlayerController: controller,
            autoPlay: false, // Always start paused, we'll control playback manually
            looping: true,
            showControls: false, // Completely disable Chewie controls
            showControlsOnInitialize: false,
            allowFullScreen: false,
            allowMuting: false,
            allowPlaybackSpeedChanging: false,
            materialProgressColors: ChewieProgressColors(
              playedColor: Colors.transparent,
              handleColor: Colors.transparent,
              backgroundColor: Colors.transparent,
              bufferedColor: Colors.transparent,
            ),
            aspectRatio: video.width != null && video.height != null 
                ? video.width! / video.height! 
                : 9 / 16, // Default portrait aspect ratio
          );
          chewieController.value = chewie;
          
          if (muted) {
            controller.setVolume(0.0);
          }

          isLoading.value = false;
          
          // Manually control autoplay based on our rules (after everything is set up)
          Future.microtask(() {
            if (shouldAutoPlay) {
              controller.play();
            }
          });
        }).catchError((error) {
          hasError.value = true;
          isLoading.value = false;
        });
      }

      return () {
        chewieController.value?.dispose();
        videoController.value?.dispose();
      };
    }, [video.videoUrl]); // Remove shouldAutoPlay and isTabActive dependencies to prevent recreating controllers

    // Stop video when switching tabs
    useEffect(() {
      if (shouldStopVideo && videoController.value != null && videoController.value!.value.isPlaying) {
        videoController.value!.pause();
      }
      return null;
    }, [shouldStopVideo]);
    
    // Reset manual pause when switching tabs (so videos can autoplay on new tab)
    useEffect(() {
      if (!isTabActive) {
        // When leaving this tab, allow videos to autoplay when returning
        isManuallyPaused.value = false;
      }
      return null;
    }, [isTabActive]);

    // Control playback based on authentication and autoplay rules
    useEffect(() {
      if (videoController.value != null && videoController.value!.value.isInitialized) {
        final isPlaying = videoController.value!.value.isPlaying;
        
        if (shouldAutoPlay && !isPlaying) {
          videoController.value!.play();
        } else if (!shouldAutoPlay && isPlaying) {
          videoController.value!.pause();
        }
      }
      return null;
    }, [shouldAutoPlay, isTabActive, shouldStopVideo, videoController.value?.value.isInitialized]);
    
    // Pause video when it's no longer the current video (for swiping)
    useEffect(() {
      if (!isCurrentVideo && videoController.value != null && videoController.value!.value.isPlaying) {
        videoController.value!.pause();
        // Reset manual pause state when swiping away
        isManuallyPaused.value = false;
      }
      return null;
    }, [isCurrentVideo]);

    void toggleMute() {
      if (videoController.value != null) {
        final newMutedState = !isMuted.value;
        isMuted.value = newMutedState;
        videoController.value!.setVolume(newMutedState ? 0.0 : 1.0);
      }
    }

    if (video.videoUrl == null) {
      return Container(
        color: Colors.black,
        child: const Center(
          child: Icon(
            Icons.error_outline,
            color: Colors.white,
            size: 48,
          ),
        ),
      );
    }

    return Container(
      color: Colors.black,
      child: Stack(
        children: [
          // Video player
          if (chewieController.value != null && !hasError.value)
            Consumer(
              builder: (context, ref, child) {
                return GestureDetector(
                  onTap: () {
                    if (videoController.value != null && videoController.value!.value.isInitialized) {
                      final isPlaying = videoController.value!.value.isPlaying;
                      
                      if (isPlaying) {
                        videoController.value!.pause();
                        isManuallyPaused.value = true;
                      } else {
                        videoController.value!.play();
                        isManuallyPaused.value = false;
                      }
                    }
                  },
                  onDoubleTap: () async {
                    // Handle double tap to like
                    final activePubkey = ref.read(currentUserPubkeyProvider);
                    if (activePubkey != null) {
                      try {
                        final signer = ref.read(Signer.activeSignerProvider);
                        if (signer == null) return;
                        
                        final reaction = PartialReaction(
                          reactedOn: video,
                          emojiTag: ('+', ''), // Standard like reaction
                        );

                        final signedReaction = await reaction.signWith(signer);
                        await ref.storage.save({signedReaction});
                        await ref.storage.publish({signedReaction});
                      } catch (e) {
                        debugPrint('Failed to like video via double tap: $e');
                      }
                    }
                  },
                  child: Center(
                    child: Chewie(controller: chewieController.value!),
                  ),
                );
              },
            )
          else if (hasError.value)
            Center(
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
                    'Failed to load video',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            )
          else
            const Center(
              child: CircularProgressIndicator(
                color: Colors.white,
              ),
            ),

          // Right side engagement bar
          Positioned(
            right: 12,
            bottom: 80,
            child: Column(
              children: [
                // Like button
                _LikeButton(video: video),
                const SizedBox(height: 20),

                // Comment button
                _CommentButton(video: video),
                const SizedBox(height: 20),

                // Zap button
                _ZapButton(video: video),
                const SizedBox(height: 20),

                // Share button
                _ShareButton(video: video),
                const SizedBox(height: 20),

                // Mute button
                GestureDetector(
                  onTap: toggleMute,
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(25),
                    ),
                    child: Icon(
                      isMuted.value ? Icons.volume_off : Icons.volume_up,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Bottom info overlay
          Positioned(
            left: 12,
            right: 80,
            bottom: 80,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Author name - clickable
                if (video.author.value?.name != null)
                  GestureDetector(
                    onTap: () {
                      // Navigate to profile
                      if (video.author.value?.pubkey != null) {
                        context.push('/user/${video.author.value!.pubkey}');
                      }
                    },
                    child: Row(
                      children: [
                        ProfileAvatar(
                          profile: video.author.value,
                          radius: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '@${video.author.value?.name ?? 'Unknown'}',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 8),

                // Video description
                if (video.description.isNotEmpty)
                  NoteParser.parse(
                    context,
                    video.description,
                    textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.white,
                    ),
                    onNostrEntity: (entity) => NostrEntityWidget(
                      entity: entity,
                      colorPair: [Colors.white, Colors.white70],
                      onProfileTap: (pubkey) {
                        context.push('/user/$pubkey');
                      },
                      onHashtagTap: (hashtag) {
                        // Navigate to hashtag - could implement later
                      },
                    ),
                    onHashtagTap: (hashtag) {
                      // Navigate to hashtag - could implement later
                    },
                    onProfileTap: (pubkey) {
                      context.push('/user/$pubkey');
                    },
                  ),

                // Hashtags
                if (video.hashtags.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(
                      spacing: 8,
                      children: video.hashtags.map((tag) => Text(
                        '#$tag',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.blue[300],
                          fontWeight: FontWeight.bold,
                        ),
                      )).toList(),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  const _ActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(25),
            ),
            child: Icon(
              icon,
              color: iconColor ?? Colors.white,
              size: 28,
            ),
          ),
          if (label.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _LikeButton extends HookConsumerWidget {
  final ShortFormPortraitVideo video;

  const _LikeButton({required this.video});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activePubkey = ref.watch(currentUserPubkeyProvider);
    
    // Check if user has liked this video (look for '+' emoji reactions)
    final userHasLiked = activePubkey != null &&
        video.reactions.toList().any((r) => 
          r.author.value?.pubkey == activePubkey && 
          r.emojiTag?.$1 == '+');

    return AsyncButtonBuilder(
      onPressed: activePubkey != null ? () => _handleLike(ref) : null,
      child: Icon(
        userHasLiked ? Icons.favorite : Icons.favorite_border,
        color: userHasLiked ? Colors.red : Colors.white,
        size: 28,
      ),
      builder: (context, child, callback, buttonState) {
        return GestureDetector(
          onTap: buttonState.maybeWhen(
            loading: () => null,
            orElse: () => callback,
          ),
          child: Column(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(25),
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
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '${video.reactions.length}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _handleLike(WidgetRef ref) async {
    try {
      debugPrint('Like button tapped - starting like process');
      
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        debugPrint('No active signer found');
        return;
      }
      
      debugPrint('Creating reaction for video: ${video.id}');
      final reaction = PartialReaction(
        reactedOn: video,
        emojiTag: ('+', ''), // Standard like reaction
      );

      debugPrint('Signing reaction with Amber...');
      final signedReaction = await reaction.signWith(signer);

      debugPrint('Reaction signed successfully, saving and publishing...');
      // Save locally and publish to relays
      await ref.storage.save({signedReaction});
      await ref.storage.publish({signedReaction});
      
      debugPrint('Like process completed successfully');
    } catch (e) {
      debugPrint('Failed to like video: $e');
    }
  }
}

class _CommentButton extends HookConsumerWidget {
  final ShortFormPortraitVideo video;

  const _CommentButton({required this.video});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _ActionButton(
      icon: Icons.comment_outlined,
      label: '${video.comments.length}',
      onTap: () => _showCommentModal(context, ref),
    );
  }

  void _showCommentModal(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _CommentModal(video: video),
    );
  }
}

class _ZapButton extends HookConsumerWidget {
  final ShortFormPortraitVideo video;

  const _ZapButton({required this.video});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activePubkey = ref.watch(currentUserPubkeyProvider);
    
    // Check if user has zapped this video
    final userHasZapped = activePubkey != null &&
        video.zaps.toList().any((z) => z.author.value?.pubkey == activePubkey);

    // Calculate total zap amount for display
    final totalSats = video.zaps.toList().fold(0, (sum, zap) => sum + zap.amount);
    final displayText = totalSats > 0 ? _formatSatAmount(totalSats) : '${video.zaps.length}';

    return _ActionButton(
      icon: Icons.bolt,
      iconColor: userHasZapped ? Colors.orange : Colors.white,
      label: displayText,
      onTap: activePubkey != null ? () => _showZapDialog(context, ref) : () {},
    );
  }

  String _formatSatAmount(int sats) {
    if (sats >= 1000000) return '${(sats / 1000000).toStringAsFixed(1)}M';
    if (sats >= 1000) return '${(sats / 1000).toStringAsFixed(1)}K';
    return '$sats';
  }

  void _showZapDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => _ZapDialog(video: video),
    );
  }
}

class _ShareButton extends StatelessWidget {
  final ShortFormPortraitVideo video;

  const _ShareButton({required this.video});

  @override
  Widget build(BuildContext context) {
    return _ActionButton(
      icon: Icons.share,
      label: '',
      onTap: () => _handleShare(context),
    );
  }

  void _handleShare(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => _ShareOptionsModal(video: video),
    );
  }
}

class _ShareOptionsModal extends StatelessWidget {
  final ShortFormPortraitVideo video;

  const _ShareOptionsModal({required this.video});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(top: 12, bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey[400],
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            
            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                'Share Video',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            
            // Share options
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Copy URL to Clipboard
                  _ShareOptionTile(
                    icon: Icons.content_copy,
                    title: 'Copy URL to Clipboard',
                    subtitle: 'Share the video link',
                    onTap: () => _copyToClipboard(context),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  // Share to Nostr
                  _ShareOptionTile(
                    icon: Icons.edit_note,
                    title: 'Share to Nostr',
                    subtitle: 'Create a note about this video',
                    onTap: () => _shareToNostr(context),
                  ),
                  
                  const SizedBox(height: 8),
                  
                  // Share via DM
                  _ShareOptionTile(
                    icon: Icons.message,
                    title: 'Share via DM',
                    subtitle: 'Send privately to someone',
                    onTap: () => _shareViaDM(context),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _copyToClipboard(BuildContext context) async {
    Navigator.pop(context);
    try {
      final shareUrl = 'https://vlogstr.com/video/${video.id}';
      await Clipboard.setData(ClipboardData(text: shareUrl));
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Video link copied to clipboard!'),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
            action: SnackBarAction(
              label: 'Test Link',
              textColor: Colors.white,
              onPressed: () {
                context.push('/video/${video.id}');
              },
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to copy video link'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  void _shareToNostr(BuildContext context) {
    Navigator.pop(context);
    context.push('/compose-note', extra: {'videoModel': video});
  }

  void _shareViaDM(BuildContext context) {
    Navigator.pop(context);
    context.push('/select-contact', extra: {'videoModel': video});
  }
}

class _ShareOptionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ShareOptionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          icon,
          color: Theme.of(context).colorScheme.primary,
          size: 24,
        ),
      ),
      title: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Colors.grey[600],
        ),
      ),
      onTap: onTap,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
    );
  }
}

class _CommentModal extends HookConsumerWidget {
  final ShortFormPortraitVideo video;

  const _CommentModal({required this.video});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textController = useTextEditingController();
    final activePubkey = ref.watch(currentUserPubkeyProvider);

    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          // Header
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Row(
              children: [
                Text(
                  'Comments',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Spacer(),
                Text('${video.comments.length}'),
              ],
            ),
          ),

          // Comments list
          Expanded(
            child: video.comments.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.comment_outlined,
                          size: 64,
                          color: Colors.grey,
                        ),
                        SizedBox(height: 16),
                        Text(
                          'No comments yet',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          'Be the first to comment!',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  )
                : Container(
                    color: Theme.of(context).colorScheme.surface,
                    child: ListView.builder(
                      padding: EdgeInsets.all(16),
                      itemCount: video.comments.length,
                      itemBuilder: (context, index) {
                        final comment = video.comments.toList()[index];
                        return _CommentTile(comment: comment);
                      },
                    ),
                  ),
          ),

          // Comment input
          if (activePubkey != null)
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: textController,
                      decoration: InputDecoration(
                        hintText: 'Add a comment...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(25),
                        ),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                      ),
                      maxLines: null,
                    ),
                  ),
                  SizedBox(width: 8),
                  AsyncButtonBuilder(
                    onPressed: () => _postComment(ref, textController),
                    child: Icon(Icons.send),
                    builder: (context, child, callback, buttonState) {
                      return IconButton(
                        onPressed: buttonState.maybeWhen(
                          loading: () => null,
                          orElse: () => textController.text.trim().isEmpty ? null : callback,
                        ),
                        icon: buttonState.maybeWhen(
                          loading: () => SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          orElse: () => child,
                        ),
                      );
                    },
                  ),
                ],
              ),
            )
          else
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: Theme.of(context).dividerColor),
                ),
              ),
              child: Center(
                child: Text(
                  'Sign in to comment',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _postComment(WidgetRef ref, TextEditingController textController) async {
    final content = textController.text.trim();
    if (content.isEmpty) return;
    
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) return;

      final comment = PartialComment(
        content: content,
        rootModel: video, // Link comment to the video
      );

      final signedComment = await comment.signWith(signer);

      // Save locally and publish to relays
      await ref.storage.save({signedComment});
      await ref.storage.publish({signedComment});
      
      // Clear the text field on success
      textController.clear();
    } catch (e) {
      debugPrint('Failed to post comment: $e');
    }
  }
}

class _CommentTile extends StatelessWidget {
  final Comment comment;

  const _CommentTile({required this.comment});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProfileAvatar(
            profile: comment.author.value,
            radius: 16,
          ),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      comment.author.value?.name ?? 'Anonymous',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(width: 8),
                    Text(
                      _formatTimestamp(comment.createdAt),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4),
                NoteParser.parse(
                  context,
                  comment.content,
                  textStyle: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inDays > 0) {
      return '${difference.inDays}d';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}h';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}m';
    } else {
      return 'now';
    }
  }
}

class _ZapDialog extends HookConsumerWidget {
  final ShortFormPortraitVideo video;

  const _ZapDialog({required this.video});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedAmount = useState<int?>(21);
    final comment = useState<String>('');
    final customController = useTextEditingController();
    
    final quickAmounts = [21, 100, 500, 1000, 5000];
    
    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.bolt, color: Colors.orange),
          SizedBox(width: 8),
          Text('Send Zap'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Select amount in sats:'),
          SizedBox(height: 16),
          
          // Quick amount buttons
          Wrap(
            spacing: 8,
            children: quickAmounts.map((amount) {
              final isSelected = selectedAmount.value == amount;
              return FilterChip(
                label: Text('$amount'),
                selected: isSelected,
                onSelected: (selected) {
                  selectedAmount.value = amount;
                  customController.clear();
                },
              );
            }).toList(),
          ),
          
          SizedBox(height: 16),
          
          // Custom amount input
          TextField(
            controller: customController,
            decoration: InputDecoration(
              labelText: 'Custom amount',
              border: OutlineInputBorder(),
            ),
            keyboardType: TextInputType.number,
            onChanged: (value) {
              final customAmount = int.tryParse(value);
              if (customAmount != null) {
                selectedAmount.value = customAmount;
              }
            },
          ),
          
          SizedBox(height: 16),
          
          // Optional comment
          TextField(
            decoration: InputDecoration(
              labelText: 'Comment (Optional)',
              hintText: 'Add a message with your zap...',
              border: OutlineInputBorder(),
            ),
            maxLines: 3,
            onChanged: (value) {
              comment.value = value;
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        AsyncButtonBuilder(
          onPressed: selectedAmount.value != null && selectedAmount.value! > 0 
              ? () => _sendZap(context, ref, selectedAmount.value!, comment.value) 
              : null,
          child: Text('Zap ${selectedAmount.value ?? ''} sats'),
          builder: (context, child, callback, buttonState) {
            return FilledButton(
              onPressed: buttonState.maybeWhen(
                loading: () => null,
                orElse: () => callback,
              ),
              child: buttonState.maybeWhen(
                loading: () => SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
                orElse: () => child,
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _sendZap(BuildContext context, WidgetRef ref, int satAmount, String comment) async {
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        throw Exception('No active signer found. Please sign in first.');
      }

      // Check NWC connection
      final nwcString = await signer.getNWCString();
      if (nwcString == null || nwcString.isEmpty) {
        throw Exception('No wallet connected. Please connect a Lightning wallet.');
      }

      // Create zap request
      final zapRequest = PartialZapRequest();
      zapRequest.amount = satAmount * 1000; // Convert sats to millisats
      
      if (comment.isNotEmpty) {
        zapRequest.comment = comment;
      }

      // Link to recipient (video author)
      zapRequest.linkProfileByPubkey(video.author.value?.pubkey ?? '');
      
      // Link to the video being zapped
      zapRequest.linkModel(video);

      // Sign and send the zap
      final signedZapRequest = await zapRequest.signWith(signer);
      await signedZapRequest.pay();

      if (context.mounted) {
        Navigator.pop(context);
        
        // Success - show confirmation
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('⚡ Zap successful! $satAmount sats sent'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.pop(context);
        _handleZapError(context, e);
      }
    }
  }

  void _handleZapError(BuildContext context, dynamic error) {
    String message = 'Failed to send zap: $error';
    
    if (error.toString().contains('No NWC connection')) {
      message = 'No wallet connected. Please connect a Lightning wallet in your profile.';
    } else if (error.toString().contains('expired')) {
      message = 'Wallet connection expired. Please reconnect in your profile.';
    } else if (error.toString().contains('invoice')) {
      message = 'The author doesn\'t have Lightning receiving setup.';
    } else if (error.toString().contains('insufficient')) {
      message = 'Insufficient balance in your Lightning wallet.';
    } else if (error.toString().contains('rate limit')) {
      message = 'Too many requests. Please wait and try again.';
    }
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
      ),
    );
  }
}

