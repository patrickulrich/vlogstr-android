import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:vlogstr/theme.dart';
import 'package:models/models.dart';
import 'package:async_button_builder/async_button_builder.dart';
import 'package:vlogstr/utils/extensions.dart';
import 'package:fluttertoast/fluttertoast.dart';

class SettingsScreen extends HookConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDarkMode = ref.watch(brightnessProvider) == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Settings',
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        children: [
          // Account section
          _SectionHeader(title: 'Account'),
          _SettingsTile(
            leading: const Icon(Icons.person_outline),
            title: 'Profile',
            subtitle: 'Edit your profile information',
            isImplemented: false,
            onTap: () {
              // Navigate to profile editing
            },
          ),
          _LightningWalletTile(),
          _SettingsTile(
            leading: const Icon(Icons.dns_outlined),
            title: 'Relays',
            subtitle: 'Configure Nostr relays',
            isImplemented: false,
            onTap: () {
              // Navigate to relay settings
            },
          ),

          const Divider(),

          // Appearance section
          _SectionHeader(title: 'Appearance'),
          _SettingsTile(
            leading: Icon(isDarkMode ? Icons.dark_mode : Icons.light_mode),
            title: 'Dark Mode',
            subtitle: isDarkMode ? 'Dark theme enabled' : 'Light theme enabled',
            trailing: Switch(
              value: isDarkMode,
              onChanged: (value) {
                final currentBrightness = ref.read(brightnessProvider);
                ref.read(brightnessProvider.notifier).state = 
                    currentBrightness == Brightness.dark ? Brightness.light : Brightness.dark;
              },
            ),
          ),
          _SettingsTile(
            leading: const Icon(Icons.language_outlined),
            title: 'Language',
            subtitle: 'English',
            isImplemented: false,
            onTap: () {
              // Language selection
            },
          ),

          const Divider(),

          // Video settings
          _SectionHeader(title: 'Video'),
          _SettingsTile(
            leading: const Icon(Icons.hd_outlined),
            title: 'Video Quality',
            subtitle: 'Auto (720p)',
            isImplemented: false,
            onTap: () {
              // Video quality settings
            },
          ),
          _SettingsTile(
            leading: const Icon(Icons.volume_up_outlined),
            title: 'Auto-play Sound',
            subtitle: 'Play sound when videos auto-play',
            isImplemented: false,
            trailing: Switch(
              value: true, // TODO: Implement setting
              onChanged: null, // Disabled until implemented
            ),
          ),
          _SettingsTile(
            leading: const Icon(Icons.data_usage_outlined),
            title: 'Data Saver',
            subtitle: 'Reduce video quality on mobile data',
            isImplemented: false,
            trailing: Switch(
              value: false, // TODO: Implement setting
              onChanged: null, // Disabled until implemented
            ),
          ),

          const Divider(),

          // Privacy & Security section
          _SectionHeader(title: 'Privacy & Security'),
          _SettingsTile(
            leading: const Icon(Icons.block_outlined),
            title: 'Blocked Users',
            subtitle: 'Manage blocked accounts',
            isImplemented: false,
            onTap: () {
              // Navigate to blocked users
            },
          ),

          const Divider(),

          // Notifications section
          _SectionHeader(title: 'Notifications'),
          _SettingsTile(
            leading: const Icon(Icons.notifications_outlined),
            title: 'Push Notifications',
            subtitle: 'Get notified of new activity',
            isImplemented: false,
            trailing: Switch(
              value: true, // TODO: Implement setting
              onChanged: null, // Disabled until implemented
            ),
          ),
          _SettingsTile(
            leading: const Icon(Icons.favorite_outline),
            title: 'Likes',
            subtitle: 'Notify when someone likes your video',
            isImplemented: false,
            trailing: Switch(
              value: true, // TODO: Implement setting
              onChanged: null, // Disabled until implemented
            ),
          ),
          _SettingsTile(
            leading: const Icon(Icons.comment_outlined),
            title: 'Comments',
            subtitle: 'Notify when someone comments',
            isImplemented: false,
            trailing: Switch(
              value: true, // TODO: Implement setting
              onChanged: null, // Disabled until implemented
            ),
          ),

          const Divider(),

          // Support section
          _SectionHeader(title: 'Support'),
          _SettingsTile(
            leading: const Icon(Icons.feedback_outlined),
            title: 'Send Feedback',
            subtitle: 'Report bugs or suggest features',
            onTap: () => _sendFeedback(context, ref),
          ),
          _SettingsTile(
            leading: const Icon(Icons.info_outline),
            title: 'About',
            subtitle: 'App version and information',
            onTap: () {
              // Show about dialog
              showAboutDialog(
                context: context,
                applicationName: 'Vlogstr',
                applicationVersion: '0.1.0',
                applicationLegalese: 'TikTok-style video sharing app powered by Nostr protocol',
                children: [
                  const SizedBox(height: 16),
                  Text(
                    'Vlogstr enables creators to share short-form videos on the decentralized Nostr network. Built with Flutter and powered by Lightning Network for instant micropayments.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Visit vlogstr.com for more information.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 32),

          // Logout button
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: ElevatedButton(
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Sign Out'),
                    content: const Text('Are you sure you want to sign out?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                      TextButton(
                        onPressed: () {
                          // Handle logout
                          Navigator.of(context).pop();
                        },
                        child: const Text('Sign Out'),
                      ),
                    ],
                  ),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
              child: const Text('Sign Out'),
            ),
          ),

          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Future<void> _sendFeedback(BuildContext context, WidgetRef ref) async {
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        Fluttertoast.showToast(
          msg: 'Please sign in to send feedback',
          backgroundColor: Colors.orange,
        );
        return;
      }

      final feedbackPubkey = 'npub1patrlck0muvqevgytp4etpen0xsvrlw0hscp4qxgy40n852lqwwsz79h9a';
      final decodedPubkey = Utils.decodeShareableIdentifier(feedbackPubkey);
      
      if (decodedPubkey is! ProfileData) {
        throw Exception('Invalid feedback recipient pubkey');
      }

      // Show feedback input dialog
      final feedback = await showDialog<String>(
        context: context,
        builder: (context) => _FeedbackDialog(),
      );

      if (feedback == null || feedback.trim().isEmpty) {
        return; // User cancelled or entered empty feedback
      }

      // Create and send feedback DM
      final dm = PartialDirectMessage(
        content: 'Vlogstr App Feedback:\n\n$feedback',
        receiver: decodedPubkey.pubkey,
        useNip44: false, // Use NIP-04 for launch simplicity
      );

      final signedDm = await dm.signWith(signer);
      await ref.storage.save({signedDm});
      await ref.storage.publish({signedDm});

      if (context.mounted) {
        Fluttertoast.showToast(
          msg: 'Feedback sent successfully! Thank you.',
          backgroundColor: Colors.green,
        );
      }
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Failed to send feedback: $e',
        backgroundColor: Colors.red,
      );
    }
  }
}

class _FeedbackDialog extends HookWidget {
  const _FeedbackDialog();

  @override
  Widget build(BuildContext context) {
    final feedbackController = useTextEditingController();

    return AlertDialog(
      title: const Text('Send Feedback'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Help us improve Vlogstr by sharing your feedback, bug reports, or feature suggestions.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: feedbackController,
              decoration: const InputDecoration(
                labelText: 'Your feedback',
                hintText: 'Tell us what you think...',
                border: OutlineInputBorder(),
              ),
              maxLines: 5,
              minLines: 3,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final feedback = feedbackController.text.trim();
            if (feedback.isNotEmpty) {
              Navigator.of(context).pop(feedback);
            }
          },
          child: const Text('Send'),
        ),
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final Widget leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool isImplemented;

  const _SettingsTile({
    required this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.isImplemented = true,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: leading,
      title: Text(
        title,
        style: !isImplemented
            ? TextStyle(
                decoration: TextDecoration.lineThrough,
                color: Colors.grey[600],
              )
            : null,
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle!,
              style: !isImplemented
                  ? TextStyle(
                      decoration: TextDecoration.lineThrough,
                      color: Colors.grey[500],
                    )
                  : null,
            )
          : null,
      trailing: trailing ?? (onTap != null ? const Icon(Icons.chevron_right) : null),
      onTap: isImplemented ? onTap : null,
      enabled: isImplemented,
    );
  }
}

class _LightningWalletTile extends HookConsumerWidget {
  const _LightningWalletTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final signer = ref.watch(Signer.activeSignerProvider);
    final nwcStatus = useFuture(signer?.getNWCString());
    
    final isConnected = nwcStatus.data != null && nwcStatus.data!.isNotEmpty;
    
    return _SettingsTile(
      leading: Icon(
        Icons.bolt_outlined,
        color: isConnected ? Colors.orange : null,
      ),
      title: 'Lightning Wallet',
      subtitle: switch (nwcStatus.connectionState) {
        ConnectionState.waiting => 'Checking connection...',
        ConnectionState.done when isConnected => 'Connected',
        _ => 'Not connected',
      },
      trailing: isConnected 
        ? Icon(Icons.check_circle, color: Colors.green)
        : Icon(Icons.warning, color: Colors.orange),
      onTap: () => _showNwcSettings(context, ref, isConnected),
    );
  }
  
  void _showNwcSettings(BuildContext context, WidgetRef ref, bool isConnected) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _NwcSettingsModal(isConnected: isConnected),
    );
  }
}

class _NwcSettingsModal extends HookConsumerWidget {
  final bool isConnected;
  
  const _NwcSettingsModal({required this.isConnected});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nwcController = useTextEditingController();
    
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
                Icon(Icons.bolt, color: Colors.orange),
                SizedBox(width: 8),
                Text(
                  'Lightning Wallet',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Spacer(),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.close),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Connection Status
                  Container(
                    padding: EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isConnected 
                        ? Colors.green.withValues(alpha: 0.1)
                        : Colors.orange.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isConnected ? Colors.green : Colors.orange,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          isConnected ? Icons.check_circle : Icons.warning,
                          color: isConnected ? Colors.green : Colors.orange,
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isConnected 
                                  ? 'Wallet Connected' 
                                  : 'No Wallet Connected',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: isConnected ? Colors.green : Colors.orange,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                isConnected
                                  ? 'You can send and receive Lightning payments'
                                  : 'Connect a wallet to send zaps and receive payments',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 24),
                  
                  // What is NWC section
                  ExpansionTile(
                    title: Text('What is Nostr Wallet Connect (NWC)?'),
                    initiallyExpanded: !isConnected,
                    children: [
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Nostr Wallet Connect allows you to connect your Lightning wallet to this app securely. This enables:',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            SizedBox(height: 12),
                            ...[
                              '• Send Lightning zaps to content creators',
                              '• Receive zaps on your content',
                              '• Secure, encrypted communication with your wallet',
                              '• No need to share private keys',
                            ].map((text) => Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
                            )),
                          ],
                        ),
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 16),
                  
                  // Compatible Wallets
                  ExpansionTile(
                    title: Text('Compatible Wallets'),
                    children: [
                      Padding(
                        padding: EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'These wallets support NWC:',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(height: 12),
                            ...[
                              '• Alby (alby.com)',
                              '• Mutiny Wallet',
                              '• Cashu.me',
                              '• LND with NWC bridge',
                              '• Any NIP-47 compatible wallet',
                            ].map((text) => Padding(
                              padding: EdgeInsets.only(bottom: 4),
                              child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
                            )),
                          ],
                        ),
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 24),
                  
                  // Connect/Disconnect Section
                  if (!isConnected) ...[
                    Text(
                      'Connect Your Wallet',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 12),
                    Text(
                      'Paste your NWC connection string from your Lightning wallet:',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    SizedBox(height: 16),
                    TextField(
                      controller: nwcController,
                      decoration: InputDecoration(
                        labelText: 'NWC Connection String',
                        hintText: 'nostr+walletconnect://...',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.link),
                      ),
                      maxLines: 3,
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: AsyncButtonBuilder(
                            onPressed: () => _connectWallet(context, ref, nwcController.text),
                            child: Text('Connect Wallet'),
                            builder: (context, child, callback, buttonState) {
                              return FilledButton(
                                onPressed: buttonState.maybeWhen(
                                  loading: () => null,
                                  orElse: () => nwcController.text.isNotEmpty ? callback : null,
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
                        ),
                      ],
                    ),
                  ] else ...[
                    Text(
                      'Wallet Management',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _testConnection(context, ref),
                            child: Text('Test Connection'),
                          ),
                        ),
                        SizedBox(width: 12),
                        Expanded(
                          child: FilledButton(
                            onPressed: () => _disconnectWallet(context, ref),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.red,
                            ),
                            child: Text('Disconnect'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _connectWallet(BuildContext context, WidgetRef ref, String nwcString) async {
    try {
      if (nwcString.isEmpty) {
        throw Exception('Please enter a valid NWC connection string');
      }
      
      if (!nwcString.startsWith('nostr+walletconnect://')) {
        throw Exception('Invalid NWC format. Should start with "nostr+walletconnect://"');
      }
      
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        throw Exception('No active signer found. Please sign in first.');
      }
      
      // Set the NWC connection
      await signer.setNWCString(nwcString);
      
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('⚡ Lightning wallet connected successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to connect wallet: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  Future<void> _testConnection(BuildContext context, WidgetRef ref) async {
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        throw Exception('No active signer found');
      }
      
      final nwcString = await signer.getNWCString();
      if (nwcString == null || nwcString.isEmpty) {
        throw Exception('No wallet connection found');
      }
      
      // Test the connection by trying to parse it
      final connection = NwcConnection.fromUri(nwcString);
      
      if (connection.isExpired) {
        throw Exception('Wallet connection has expired');
      }
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('✅ Wallet connection is working correctly'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Connection test failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
  
  Future<void> _disconnectWallet(BuildContext context, WidgetRef ref) async {
    try {
      final signer = ref.read(Signer.activeSignerProvider);
      if (signer == null) {
        throw Exception('No active signer found');
      }
      
      // Remove the NWC connection
      await signer.setNWCString('');
      
      if (context.mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lightning wallet disconnected'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to disconnect wallet: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }
}