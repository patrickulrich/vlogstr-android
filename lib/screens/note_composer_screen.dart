import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:go_router/go_router.dart';
import 'package:models/models.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../providers/auth_provider.dart';

class NoteComposerScreen extends HookConsumerWidget {
  final dynamic videoModel; // Can be Video or ShortFormPortraitVideo

  const NoteComposerScreen({super.key, this.videoModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contentController = useTextEditingController();
    final isPublishing = useState(false);
    
    // Authentication
    final currentUserPubkey = ref.watch(currentUserPubkeyProvider);
    final signer = ref.read(Signer.activeSignerProvider);

    // Extract video information
    final String videoUrl = videoModel is Video 
        ? (videoModel as Video).videoUrl ?? ''
        : (videoModel as ShortFormPortraitVideo).videoUrl ?? '';
    final String videoTitle = videoModel is Video 
        ? (videoModel as Video).title ?? ''
        : (videoModel as ShortFormPortraitVideo).title ?? '';
    
    // Create vlogstr.com URL for sharing
    final String vlogstrUrl = videoModel != null 
        ? 'https://vlogstr.com/video/${videoModel.id}'
        : '';

    // Generate NIP-71 link using Utils
    final String nip71Link = videoModel != null 
        ? Utils.encodeShareableIdentifier(EventInput(
            eventId: videoModel.id,
            relays: ['wss://relay.damus.io', 'wss://relay.primal.net'],
            author: videoModel.pubkey,
            kind: videoModel is Video ? 21 : 22,
          ))
        : '';


    Future<void> publishNote() async {
      if (signer == null) {
        Fluttertoast.showToast(
          msg: 'Please sign in to publish notes',
          backgroundColor: Colors.orange,
        );
        return;
      }

      if (contentController.text.trim().isEmpty) {
        Fluttertoast.showToast(
          msg: 'Please write some content',
          backgroundColor: Colors.orange,
        );
        return;
      }

      isPublishing.value = true;

      try {
        // Create partial note
        final partialNote = PartialNote(contentController.text.trim());

        // Sign the note
        final signedNote = await partialNote.signWith(signer);

        // Save and publish
        await signedNote.save();
        await signedNote.publish();

        if (context.mounted) {
          Fluttertoast.showToast(
            msg: 'Note published successfully!',
            backgroundColor: Colors.green,
          );
          context.pop();
        }
      } catch (e) {
        Fluttertoast.showToast(
          msg: 'Failed to publish note: $e',
          backgroundColor: Colors.red,
        );
      } finally {
        isPublishing.value = false;
      }
    }

    // Show sign-in prompt if not authenticated
    if (currentUserPubkey == null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Compose Note'),
        ),
        body: const Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.edit_outlined,
                size: 64,
                color: Colors.grey,
              ),
              SizedBox(height: 16),
              Text(
                'Sign in to compose notes',
                style: TextStyle(fontSize: 18),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Compose Note'),
        actions: [
          AsyncButtonBuilder(
            onPressed: isPublishing.value ? null : publishNote,
            child: Text(isPublishing.value ? 'Publishing...' : 'Publish'),
            builder: (context, child, callback, buttonState) {
              return TextButton(
                onPressed: callback,
                child: child,
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Video preview (if sharing a video)
          if (videoModel != null)
            Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 80,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Icon(
                      Icons.play_arrow,
                      color: Colors.grey,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          videoTitle.isNotEmpty ? videoTitle : 'My Video',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Video (NIP-71)',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          // Content input
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: contentController,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                decoration: const InputDecoration(
                  hintText: 'Share your thoughts...',
                  border: InputBorder.none,
                ),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          ),

          // Quick insertion buttons
          if (videoModel != null)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                border: Border(
                  top: BorderSide(color: Colors.grey[300]!),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quick Insert:',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _QuickInsertChip(
                        label: 'Video URL',
                        onTap: () => _insertText(contentController, videoUrl),
                      ),
                      _QuickInsertChip(
                        label: 'NIP-71 Link',
                        onTap: () => _insertText(contentController, nip71Link),
                      ),
                      // Vlogstr URL for all users
                      if (vlogstrUrl.isNotEmpty)
                        _QuickInsertChip(
                          label: 'Vlogstr URL',
                          onTap: () => _insertText(contentController, vlogstrUrl),
                        ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _insertText(TextEditingController controller, String text) {
    final currentText = controller.text;
    final selection = controller.selection;
    final newText = currentText.replaceRange(
      selection.start,
      selection.end,
      text,
    );
    controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(
        offset: selection.start + text.length,
      ),
    );
  }
}

class _QuickInsertChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _QuickInsertChip({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.3),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.add,
              size: 14,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}