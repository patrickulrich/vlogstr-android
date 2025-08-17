import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:models/models.dart';

class EngagementRow extends ConsumerWidget {
  final Model model;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onZap;
  final VoidCallback? onShare;

  const EngagementRow({
    super.key,
    required this.model,
    this.onLike,
    this.onComment,
    this.onZap,
    this.onShare,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: [
        // Like button
        IconButton(
          onPressed: onLike,
          icon: const Icon(Icons.favorite_border),
          iconSize: 20,
        ),
        Text(
          '${model.reactions.length}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(width: 16),

        // Comment button
        IconButton(
          onPressed: onComment,
          icon: const Icon(Icons.comment_outlined),
          iconSize: 20,
        ),
        Text(
          '${model.reactions.length}', // Using reactions for now
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(width: 16),

        // Zap button
        IconButton(
          onPressed: onZap,
          icon: const Icon(Icons.bolt_outlined),
          iconSize: 20,
        ),
        Text(
          '${model.zaps.length}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const Spacer(),

        // Share button
        IconButton(
          onPressed: onShare,
          icon: const Icon(Icons.share_outlined),
          iconSize: 20,
        ),
      ],
    );
  }
}