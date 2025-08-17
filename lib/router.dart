import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:vlogstr/screens/main_screen.dart';
import 'package:vlogstr/screens/home_screen.dart';
import 'package:vlogstr/screens/discover_screen.dart';
import 'package:vlogstr/screens/recorder_screen.dart';
import 'package:vlogstr/screens/dashboard_screen.dart';
import 'package:vlogstr/screens/settings_screen.dart';
import 'package:vlogstr/screens/video_view_screen.dart';
import 'package:vlogstr/screens/profile_screen.dart';
import 'package:vlogstr/screens/video_publish_screen.dart';
import 'package:vlogstr/screens/note_composer_screen.dart';
import 'package:vlogstr/screens/contact_selection_screen.dart';
import 'package:vlogstr/providers/blossom_upload_provider.dart';
import 'dart:io';

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const MainScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/discover',
        builder: (context, state) => const DiscoverScreen(),
      ),
      GoRoute(
        path: '/recorder',
        builder: (context, state) => const RecorderScreen(),
      ),
      GoRoute(
        path: '/dashboard',
        builder: (context, state) => const DashboardScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
      // Deep link support for vlogstr.com/video/[id]
      GoRoute(
        path: '/video/:videoId',
        builder: (context, state) {
          final videoId = state.pathParameters['videoId']!;
          return VideoViewScreen(videoId: videoId);
        },
      ),
      // Profile page
      GoRoute(
        path: '/user/:pubkey',
        builder: (context, state) {
          final pubkey = state.pathParameters['pubkey']!;
          return ProfileScreen(pubkey: pubkey);
        },
      ),
      // Video publish screen (expects extra data)
      GoRoute(
        path: '/video-publish',
        builder: (context, state) {
          final args = state.extra as Map<String, dynamic>;
          final uploadResult = args['uploadResult'] as UploadResult;
          final videoFile = args['videoFile'] as File;
          return VideoPublishScreen(
            uploadResult: uploadResult,
            videoFile: videoFile,
          );
        },
      ),
      // Note composer screen (optionally with video model)
      GoRoute(
        path: '/compose-note',
        builder: (context, state) {
          final args = state.extra as Map<String, dynamic>?;
          final videoModel = args?['videoModel'];
          return NoteComposerScreen(videoModel: videoModel);
        },
      ),
      // Contact selection for DM sharing
      GoRoute(
        path: '/select-contact',
        builder: (context, state) {
          final args = state.extra as Map<String, dynamic>?;
          final videoModel = args?['videoModel'];
          return ContactSelectionScreen(videoModel: videoModel);
        },
      ),
    ],
  );
});
