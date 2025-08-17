import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:models/models.dart';
import 'package:async_button_builder/async_button_builder.dart';
import '../utils/extensions.dart';

class ProfileEditDialog extends HookConsumerWidget {
  final Profile? profile;

  const ProfileEditDialog({super.key, this.profile});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nameController = useTextEditingController(text: profile?.name ?? '');
    final aboutController = useTextEditingController(text: profile?.about ?? '');
    final websiteController = useTextEditingController(text: profile?.website ?? '');
    final pictureController = useTextEditingController(text: profile?.pictureUrl ?? '');
    final isUpdating = useState(false);

    Future<void> updateProfile() async {
      if (isUpdating.value) return;
      
      isUpdating.value = true;
      try {
        final signer = ref.read(Signer.activeSignerProvider);
        if (signer == null) throw Exception('No signer available');

        final partialProfile = PartialProfile(
          name: nameController.text.trim().isEmpty ? null : nameController.text.trim(),
          about: aboutController.text.trim().isEmpty ? null : aboutController.text.trim(),
          website: websiteController.text.trim().isEmpty ? null : websiteController.text.trim(),
          pictureUrl: pictureController.text.trim().isEmpty ? null : pictureController.text.trim(),
        );

        final signedProfile = await partialProfile.signWith(signer);
        
        // Save locally and publish
        await ref.storage.save({signedProfile});
        await ref.storage.publish({signedProfile});

        if (context.mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated successfully!'),
              backgroundColor: Colors.green,
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to update profile: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      } finally {
        isUpdating.value = false;
      }
    }

    return AlertDialog(
      title: const Text('Edit Profile'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'Username',
                hintText: 'Your username (e.g., alice)',
                border: OutlineInputBorder(),
              ),
              maxLength: 50,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: aboutController,
              decoration: const InputDecoration(
                labelText: 'About',
                hintText: 'Tell people about yourself...',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              maxLength: 500,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: websiteController,
              decoration: const InputDecoration(
                labelText: 'Website',
                hintText: 'https://yourwebsite.com',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              maxLength: 200,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: pictureController,
              decoration: const InputDecoration(
                labelText: 'Profile Picture URL',
                hintText: 'https://example.com/profile.jpg',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.url,
              maxLength: 500,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: isUpdating.value ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        AsyncButtonBuilder(
          onPressed: isUpdating.value ? null : updateProfile,
          child: const Text('Save'),
          builder: (context, child, callback, buttonState) {
            return FilledButton(
              onPressed: buttonState.maybeWhen(
                loading: () => null,
                orElse: () => callback,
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
    );
  }
}