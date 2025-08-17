import 'dart:io';
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:video_player/video_player.dart';
import 'package:models/models.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:go_router/go_router.dart';
import '../providers/blossom_upload_provider.dart';
import '../utils/extensions.dart';

class VideoPublishScreen extends HookConsumerWidget {
  final UploadResult uploadResult;
  final File videoFile;

  const VideoPublishScreen({
    super.key,
    required this.uploadResult,
    required this.videoFile,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titleController = useTextEditingController();
    final descriptionController = useTextEditingController();
    final hashtagController = useTextEditingController();
    final hashtags = useState<Set<String>>({});
    final isPublishing = useState(false);
    final videoController = useState<VideoPlayerController?>(null);
    final forceShortForm = useState(false);

    // Initialize video player
    useEffect(() {
      final controller = VideoPlayerController.file(videoFile);
      controller.initialize().then((_) {
        videoController.value = controller;
      });
      
      return () {
        controller.dispose();
      };
    }, []);

    Future<void> publishVideoEvent() async {
      if (isPublishing.value) return;
      
      final title = titleController.text.trim();
      final description = descriptionController.text.trim();
      
      if (title.isEmpty) {
        Fluttertoast.showToast(
          msg: 'Please add a title for your video',
          backgroundColor: Colors.orange,
        );
        return;
      }

      isPublishing.value = true;

      try {
        final signer = ref.read(Signer.activeSignerProvider);
        if (signer == null) {
          throw Exception('No signer available');
        }
        
        // Get video metadata
        final controller = videoController.value;
        String? dimensions;
        int? duration;
        
        if (controller?.value.isInitialized == true) {
          final size = controller!.value.size;
          dimensions = '${size.width.toInt()}x${size.height.toInt()}';
          duration = controller.value.duration.inSeconds;
        }

        // Determine if this should be a short-form video
        // Use user's choice, or fall back to automatic detection based on orientation
        bool isShortForm = forceShortForm.value;
        if (!forceShortForm.value && controller?.value.isInitialized == true) {
          final size = controller!.value.size;
          isShortForm = size.height > size.width; // Portrait orientation
        }

        // Debug logging
        debugPrint('Creating video with:');
        debugPrint('videoUrl: ${uploadResult.url}');
        debugPrint('title: $title');
        debugPrint('description: $description');
        debugPrint('hashtags: ${hashtags.value}');
        debugPrint('dimensions: $dimensions');
        debugPrint('duration: $duration');
        debugPrint('forceShortForm: ${forceShortForm.value}');
        debugPrint('isShortForm: $isShortForm');
        
        // Declare signedVideo outside the if/else blocks
        dynamic signedVideo;
        
        // Create the video model with only basic info, then add proper NIP-71 imeta tag
        if (isShortForm) {
          final shortFormVideo = PartialShortFormPortraitVideo(
            videoUrl: uploadResult.url, // This may still create a basic url tag
            title: title.isNotEmpty ? title : null,
            description: description.isNotEmpty ? description : null,
            altText: title.isNotEmpty ? 'Short video: $title' : null,
          );
          
          // Remove any auto-generated individual tags that conflict with NIP-71
          shortFormVideo.event.removeTag('url');
          shortFormVideo.event.removeTag('m');
          shortFormVideo.event.removeTag('size');
          shortFormVideo.event.removeTag('duration');
          shortFormVideo.event.removeTag('dim');
          shortFormVideo.event.removeTag('x');
          
          // Add proper NIP-71 imeta tag (following spec order: dim first, then url)
          final imetaValues = <String>[
            if (dimensions != null) 'dim $dimensions',
            'url ${uploadResult.url}',
            'x ${uploadResult.hash}',
            if (uploadResult.mimeType != null) 'm ${uploadResult.mimeType}',
            'service blossom',
          ];
          shortFormVideo.event.addTag('imeta', imetaValues);
          
          // Add required/optional NIP-71 tags
          if (duration != null) {
            shortFormVideo.event.addTag('duration', ['$duration']);
          }
          shortFormVideo.event.addTag('published_at', ['${DateTime.now().millisecondsSinceEpoch ~/ 1000}']);
          
          // Add hashtags as separate t tags
          if (hashtags.value.isNotEmpty) {
            for (final tag in hashtags.value) {
              shortFormVideo.event.addTag('t', [tag]);
            }
          }
          
          signedVideo = await shortFormVideo.signWith(signer);
          
          await ref.storage.save({signedVideo});
          await ref.storage.publish({signedVideo});
        } else {
          final video = PartialVideo(
            videoUrl: uploadResult.url, // This may still create a basic url tag
            title: title.isNotEmpty ? title : null,
            description: description.isNotEmpty ? description : null,
            altText: title.isNotEmpty ? 'Video: $title' : null,
          );
          
          // Remove any auto-generated individual tags that conflict with NIP-71
          video.event.removeTag('url');
          video.event.removeTag('m');
          video.event.removeTag('size');
          video.event.removeTag('duration');
          video.event.removeTag('dim');
          video.event.removeTag('x');
          
          // Add proper NIP-71 imeta tag (following spec order: dim first, then url)
          final imetaValues = <String>[
            if (dimensions != null) 'dim $dimensions',
            'url ${uploadResult.url}',
            'x ${uploadResult.hash}',
            if (uploadResult.mimeType != null) 'm ${uploadResult.mimeType}',
            'service blossom',
          ];
          video.event.addTag('imeta', imetaValues);
          
          // Add required/optional NIP-71 tags
          if (duration != null) {
            video.event.addTag('duration', ['$duration']);
          }
          video.event.addTag('published_at', ['${DateTime.now().millisecondsSinceEpoch ~/ 1000}']);
          
          // Add hashtags as separate t tags
          if (hashtags.value.isNotEmpty) {
            for (final tag in hashtags.value) {
              video.event.addTag('t', [tag]);
            }
          }
          
          signedVideo = await video.signWith(signer);
          
          await ref.storage.save({signedVideo});
          await ref.storage.publish({signedVideo});
        }

        Fluttertoast.showToast(
          msg: 'Video published successfully!',
          backgroundColor: Colors.green,
        );

        // Wait a moment then navigate to the published video
        await Future.delayed(const Duration(seconds: 2));
        
        if (context.mounted) {
          context.go('/video/${signedVideo.id}');
        }
        
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to publish video: $e',
          backgroundColor: Colors.red,
        );
      } finally {
        isPublishing.value = false;
      }
    }

    void addHashtag() {
      final tag = hashtagController.text.trim().toLowerCase();
      if (tag.isNotEmpty && !hashtags.value.contains(tag)) {
        hashtags.value = {...hashtags.value, tag};
        hashtagController.clear();
      }
    }

    void removeHashtag(String tag) {
      hashtags.value = Set.from(hashtags.value)..remove(tag);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Publish Video'),
        actions: [
          AsyncButtonBuilder(
            onPressed: isPublishing.value ? null : publishVideoEvent,
            child: const Text('Publish'),
            builder: (context, child, callback, _) {
              return TextButton(
                onPressed: callback,
                child: isPublishing.value
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : child,
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Video preview
            Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: videoController.value?.value.isInitialized == true
                    ? AspectRatio(
                        aspectRatio: videoController.value!.value.aspectRatio,
                        child: VideoPlayer(videoController.value!),
                      )
                    : const Center(
                        child: CircularProgressIndicator(),
                      ),
              ),
            ),
            
            const SizedBox(height: 24),

            // Title input
            Text(
              'Title *',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: titleController,
              decoration: const InputDecoration(
                hintText: 'Give your video a catchy title...',
                border: OutlineInputBorder(),
              ),
              maxLength: 100,
            ),

            const SizedBox(height: 16),

            // Description input
            Text(
              'Description',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: descriptionController,
              decoration: const InputDecoration(
                hintText: 'Tell people what your video is about...',
                border: OutlineInputBorder(),
              ),
              maxLines: 4,
              maxLength: 500,
            ),

            const SizedBox(height: 16),

            // Video type selection
            Text(
              'Video Type',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Auto-detect based on video orientation',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          videoController.value?.value.isInitialized == true 
                            ? (videoController.value!.value.size.height > videoController.value!.value.size.width
                                ? 'Portrait → Short-form video (kind 22)'
                                : 'Landscape → Regular video (kind 21)')
                            : 'Detecting...',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: forceShortForm.value,
                    onChanged: (value) => forceShortForm.value = value,
                  ),
                ],
              ),
            ),
            if (forceShortForm.value)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Force short-form video (kind 22) regardless of orientation',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

            const SizedBox(height: 16),

            // Hashtags
            Text(
              'Hashtags',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            
            // Hashtag input
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: hashtagController,
                    decoration: const InputDecoration(
                      hintText: 'Add hashtag...',
                      border: OutlineInputBorder(),
                      prefixText: '#',
                    ),
                    onSubmitted: (_) => addHashtag(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: addHashtag,
                  child: const Text('Add'),
                ),
              ],
            ),
            
            const SizedBox(height: 12),
            
            // Display hashtags
            if (hashtags.value.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: hashtags.value.map((tag) {
                  return Chip(
                    label: Text('#$tag'),
                    onDeleted: () => removeHashtag(tag),
                    deleteIcon: const Icon(Icons.close, size: 16),
                  );
                }).toList(),
              ),

            const SizedBox(height: 24),

            // Upload info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Upload Info',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _InfoRow('URL', uploadResult.url),
                  _InfoRow('Hash', '${uploadResult.hash.substring(0, 16)}...'),
                  _InfoRow('Type', uploadResult.mimeType ?? 'Unknown'),
                  _InfoRow('Size', '${(uploadResult.size / 1024 / 1024).toStringAsFixed(1)} MB'),
                  if (videoController.value?.value.isInitialized == true) ...[
                    _InfoRow('Duration', '${videoController.value!.value.duration.inSeconds}s'),
                    _InfoRow('Dimensions', 
                      '${videoController.value!.value.size.width.toInt()}x${videoController.value!.value.size.height.toInt()}'),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Publish button (full width)
            SizedBox(
              width: double.infinity,
              child: AsyncButtonBuilder(
                onPressed: isPublishing.value ? null : publishVideoEvent,
                child: Text(isPublishing.value ? 'Publishing...' : 'Publish Video'),
                builder: (context, child, callback, _) {
                  return FilledButton.icon(
                    onPressed: callback,
                    icon: isPublishing.value
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : const Icon(Icons.publish),
                    label: child,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodySmall,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}