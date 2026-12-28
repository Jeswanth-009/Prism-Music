import 'package:flutter/material.dart';

import '../../../core/services/smart_playlist_service.dart';
import '../../pages/smart_playlist_page.dart';
import '../../theme/prism_theme.dart';

/// Card tile representing a computed dynamic smart playlist.
///
/// The playlist's hue tints a quiet card — loud gradient fills pulled the
/// whole rail off-palette; the hue still identifies the mix.
class SmartPlaylistCard extends StatelessWidget {
  final SmartPlaylist smartPlaylist;

  const SmartPlaylistCard({super.key, required this.smartPlaylist});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hue = smartPlaylist.gradientColors.first;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: PrismSpacing.xs),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            hue.withValues(alpha: .16),
            theme.colorScheme.surfaceContainer,
          ),
          borderRadius: BorderRadius.circular(PrismRadius.sm),
        ),
        child: Icon(smartPlaylist.icon, color: theme.colorScheme.primary),
      ),
      title: Text(smartPlaylist.title, style: theme.textTheme.titleSmall),
      subtitle: Text(
        smartPlaylist.subtitle,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '${smartPlaylist.trackCount}',
            style: theme.textTheme.labelSmall,
          ),
          const Icon(Icons.chevron_right_rounded),
        ],
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => SmartPlaylistPage(smartPlaylist: smartPlaylist),
        ),
      ),
    );
  }
}
