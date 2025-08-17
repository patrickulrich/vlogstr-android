import 'package:amber_signer/amber_signer.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:models/models.dart';

// Amber signer provider
final amberSignerProvider = Provider<AmberSigner>(AmberSigner.new);

// Current user's pubkey provider
final currentUserPubkeyProvider = Provider<String?>((ref) {
  return ref.watch(Signer.activePubkeyProvider);
});

// Current user's profile provider
final currentUserProfileProvider = Provider<Profile?>((ref) {
  final pubkey = ref.watch(currentUserPubkeyProvider);
  if (pubkey == null) return null;
  
  return ref.watch(Signer.activeProfileProvider(LocalAndRemoteSource()));
});

// Current user's contact list provider
final currentUserContactListProvider = Provider<AsyncValue<ContactList?>>((ref) {
  final pubkey = ref.watch(currentUserPubkeyProvider);
  if (pubkey == null) return const AsyncValue.data(null);
  
  final contactListState = ref.watch(
    query<ContactList>(
      authors: {pubkey},
      limit: 1,
      source: LocalAndRemoteSource(stream: true),
      and: (contactList) => {contactList.following},
    ),
  );
  
  return switch (contactListState) {
    StorageLoading() => const AsyncValue.loading(),
    StorageError(:final exception) => AsyncValue.error(exception, StackTrace.current),
    StorageData(:final models) => AsyncValue.data(models.firstOrNull),
  };
});

// Following pubkeys set provider
final followingPubkeysProvider = Provider<Set<String>>((ref) {
  final contactListAsync = ref.watch(currentUserContactListProvider);
  return contactListAsync.when(
    data: (contactList) => contactList?.followingPubkeys ?? {},
    loading: () => {},
    error: (_, __) => {},
  );
});