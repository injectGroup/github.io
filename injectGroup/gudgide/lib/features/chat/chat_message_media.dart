import 'package:material_ui/material_ui.dart';
import 'package:gudgide/services/community_chat_service.dart';

/// Renders Tier-1 chat image attachments inside a message bubble.
class ChatMessageMedia extends StatelessWidget {
  const ChatMessageMedia({
    super.key,
    required this.media,
    this.maxWidth = 240,
  });

  final List<ChatMediaItem> media;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    if (media.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in media)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxWidth,
                  maxHeight: maxWidth,
                ),
                child: Image.network(
                  item.downloadUrl,
                  fit: BoxFit.cover,
                  width: maxWidth,
                  errorBuilder: (_, _, _) => Container(
                    width: maxWidth,
                    height: 120,
                    alignment: Alignment.center,
                    color: scheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  loadingBuilder: (context, child, progress) {
                    if (progress == null) return child;
                    return SizedBox(
                      width: maxWidth,
                      height: 140,
                      child: Center(
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          value: progress.expectedTotalBytes != null
                              ? progress.cumulativeBytesLoaded /
                                  progress.expectedTotalBytes!
                              : null,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }
}
