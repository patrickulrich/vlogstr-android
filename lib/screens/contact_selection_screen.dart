import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:models/models.dart';
import 'package:go_router/go_router.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../widgets/common/profile_avatar.dart';
import '../providers/auth_provider.dart';
import '../utils/extensions.dart';

class ContactSelectionScreen extends HookConsumerWidget {
  final dynamic videoModel; // Can be Video or ShortFormPortraitVideo

  const ContactSelectionScreen({super.key, required this.videoModel});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final searchController = useTextEditingController();
    final searchQuery = useState('');
    final currentUserPubkey = ref.watch(currentUserPubkeyProvider);

    // Get user's contact list (following)
    final contactListState = currentUserPubkey != null
        ? ref.watch(currentUserContactListProvider)
        : AsyncValue.data(null);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Share via DM'),
        backgroundColor: Theme.of(context).colorScheme.surface,
      ),
      body: Column(
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Search contacts...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
              ),
              onChanged: (value) {
                searchQuery.value = value.toLowerCase();
              },
            ),
          ),

          // Contact list
          Expanded(
            child: contactListState.when(
              loading: () => const Center(
                child: CircularProgressIndicator(),
              ),
              error: (error, stackTrace) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 64,
                      color: Colors.grey,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Failed to load contacts',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      error.toString(),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
              data: (contactList) => contactList?.followingPubkeys.isEmpty ?? true
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 64,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No contacts found',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Follow some people to send them DMs',
                            style: TextStyle(
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _ContactList(
                      contactList: contactList!,
                      searchQuery: searchQuery.value,
                      videoModel: videoModel,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ContactList extends ConsumerWidget {
  final ContactList contactList;
  final String searchQuery;
  final dynamic videoModel;

  const _ContactList({
    required this.contactList,
    required this.searchQuery,
    required this.videoModel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Query profiles for the contacts
    final profilesState = ref.watch(
      query<Profile>(
        authors: contactList.followingPubkeys,
        source: LocalAndRemoteSource(stream: true, background: true),
      ),
    );

    return switch (profilesState) {
      StorageLoading() => const Center(
          child: CircularProgressIndicator(),
        ),
      StorageError(:final exception) => Center(
          child: Text('Error loading profiles: $exception'),
        ),
      StorageData(:final models) => _buildContactList(context, ref, models.cast<Profile>()),
      InternalStorageData(:final models) => _buildContactList(context, ref, models.cast<Profile>()),
    };
  }

  Widget _buildContactList(BuildContext context, WidgetRef ref, List<Profile> profiles) {
    // Filter profiles based on search query
    final filteredProfiles = searchQuery.isEmpty
        ? profiles
        : profiles.where((profile) {
            final name = profile.name?.toLowerCase() ?? '';
            final about = profile.about?.toLowerCase() ?? '';
            return name.contains(searchQuery) ||
                about.contains(searchQuery);
          }).toList();

    if (filteredProfiles.isEmpty) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Colors.grey,
            ),
            SizedBox(height: 16),
            Text(
              'No contacts match your search',
              style: TextStyle(
                fontSize: 16,
                color: Colors.grey,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: filteredProfiles.length,
      itemBuilder: (context, index) {
        final profile = filteredProfiles[index];
        return _ContactTile(
          profile: profile,
          videoModel: videoModel,
        );
      },
    );
  }
}

class _ContactTile extends ConsumerWidget {
  final Profile profile;
  final dynamic videoModel;

  const _ContactTile({
    required this.profile,
    required this.videoModel,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncButtonBuilder(
      onPressed: () => _sendDM(context, ref),
      child: const Text('Send'),
      builder: (context, child, callback, buttonState) {
        return ListTile(
          leading: ProfileAvatar(
            profile: profile,
            radius: 24,
          ),
          title: Text(
            profile.name ?? 'Anonymous',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: profile.about != null
              ? Text(
                  profile.about!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey[600],
                  ),
                )
              : null,
          trailing: SizedBox(
            width: 80,
            child: FilledButton(
              onPressed: buttonState.maybeWhen(
                loading: () => null,
                orElse: () => callback,
              ),
              child: buttonState.maybeWhen(
                loading: () => const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
                orElse: () => child,
              ),
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 0,
            vertical: 8,
          ),
        );
      },
    );
  }

  Future<void> _sendDM(BuildContext context, WidgetRef ref) async {
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        Fluttertoast.showToast(
          msg: 'Please sign in to send messages',
          backgroundColor: Colors.orange,
        );
        return;
      }

      // Create message content with video information
      final String videoTitle = videoModel is Video 
          ? (videoModel as Video).title ?? 'Video'
          : (videoModel as ShortFormPortraitVideo).title ?? 'Video';
      
      final String vlogstrUrl = 'https://vlogstr.com/video/${videoModel.id}';
      
      final String messageContent = '''
Check out this video: "$videoTitle"

$vlogstrUrl
''';

      // Create encrypted direct message using NIP-04 (legacy but simple)
      final dm = PartialDirectMessage(
        content: messageContent,
        receiver: profile.pubkey,
        useNip44: false, // Use NIP-04 for launch simplicity
      );

      // Sign and encrypt the message
      final signedDm = await dm.signWith(signer);

      // Save and publish
      await ref.storage.save({signedDm});
      await ref.storage.publish({signedDm});

      if (context.mounted) {
        Fluttertoast.showToast(
          msg: 'Message sent to ${profile.name ?? 'contact'}!',
          backgroundColor: Colors.green,
        );
        
        // Go back to the previous screen
        context.pop();
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Failed to send message: $e',
        backgroundColor: Colors.red,
      );
    }
  }
}