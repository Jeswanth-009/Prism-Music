import 'package:flutter/material.dart';

import '../../../core/services/settings_service.dart';
import '../../../domain/entities/playlist.dart';
import '../../pages/playlist_detail_page.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_states.dart';
import 'library_playlist_card.dart';
import '../prism/prism_artwork.dart';

/// Playlists section in the library, including search filter and grid display.
class LibraryPlaylistsSection extends StatefulWidget {
  const LibraryPlaylistsSection({
    super.key,
    required this.playlists,
    required this.showSearch,
    required this.searchController,
    required this.onToggleSearch,
    required this.onSearchChanged,
    required this.onCreatePlaylist,
    required this.onPlayPlaylist,
    required this.onRenamePlaylist,
    required this.onExportPlaylist,
    required this.onDeletePlaylist,
  });

  final List<Playlist> playlists;
  final bool showSearch;
  final TextEditingController searchController;
  final VoidCallback onToggleSearch;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onCreatePlaylist;
  final void Function(Playlist) onPlayPlaylist;
  final void Function(Playlist) onRenamePlaylist;
  final void Function(Playlist) onExportPlaylist;
  final void Function(String id, String name) onDeletePlaylist;

  @override
  State<LibraryPlaylistsSection> createState() =>
      _LibraryPlaylistsSectionState();
}

class _LibraryPlaylistsSectionState extends State<LibraryPlaylistsSection> {
  bool? _grid;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grid = _grid ?? SettingsService.instance.layoutMode != 'minimalist';
    final query = widget.searchController.text.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.playlists
        : widget.playlists.where((p) {
            return p.name.toLowerCase().contains(query) ||
                (p.description?.toLowerCase().contains(query) ?? false);
          }).toList();

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text('Playlists', style: theme.textTheme.titleMedium),
                ),
                IconButton(
                  tooltip: widget.showSearch
                      ? 'Close search'
                      : 'Search playlists',
                  onPressed: widget.onToggleSearch,
                  icon: Icon(
                    widget.showSearch
                        ? Icons.close_rounded
                        : Icons.search_rounded,
                  ),
                ),
                IconButton(
                  tooltip: grid ? 'List view' : 'Grid view',
                  onPressed: () => setState(() => _grid = !grid),
                  icon: Icon(
                    grid ? Icons.view_list_rounded : Icons.grid_view_rounded,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (widget.showSearch && widget.playlists.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: TextField(
                controller: widget.searchController,
                autofocus: true,
                decoration: InputDecoration(
                  hintText: 'Search playlists…',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: widget.searchController.text.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            widget.searchController.clear();
                            widget.onSearchChanged('');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHigh.withValues(
                    alpha: 0.5,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(PrismRadius.lg),
                    borderSide: BorderSide.none,
                  ),
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                ),
                onChanged: widget.onSearchChanged,
              ),
            ),
          ),
        if (widget.playlists.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: PrismSpacing.gutter,
              ),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(PrismRadius.md),
                ),
                tileColor: theme.colorScheme.surfaceContainer,
                leading: Icon(
                  Icons.playlist_add_rounded,
                  color: theme.colorScheme.primary,
                ),
                title: const Text('No playlists yet'),
                subtitle: const Text('Create your first playlist'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: widget.onCreatePlaylist,
              ),
            ),
          )
        else if (filtered.isEmpty)
          SliverToBoxAdapter(
            child: PrismEmptyState(
              icon: Icons.search_off_rounded,
              message: 'No matching playlists',
              hint: 'Try a different search term.',
              actionLabel: 'Clear filter',
              onAction: () {
                widget.searchController.clear();
                widget.onSearchChanged('');
              },
              compact: true,
            ),
          )
        else if (!grid)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            sliver: SliverList.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: PrismSpacing.xs),
              itemBuilder: (context, index) {
                final playlist = filtered[index];
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(PrismRadius.md),
                  ),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: PrismSpacing.sm,
                    vertical: PrismSpacing.xxs,
                  ),
                  leading: PrismArtwork(
                    url: playlist.thumbnailUrl ?? '',
                    width: 48,
                    height: 48,
                    borderRadius: PrismRadius.sm,
                  ),
                  title: Text(
                    playlist.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  subtitle: Text(
                    '${playlist.trackCount} ${playlist.trackCount == 1 ? 'song' : 'songs'}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  trailing: LibraryCardMenuButton(
                    playlist: playlist,
                    onPlay: () => widget.onPlayPlaylist(playlist),
                    onRename: () => widget.onRenamePlaylist(playlist),
                    onExport: () => widget.onExportPlaylist(playlist),
                    onDelete: () =>
                        widget.onDeletePlaylist(playlist.id, playlist.name),
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PlaylistDetailPage(playlist: playlist),
                    ),
                  ),
                );
              },
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            sliver: SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 138,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.86,
              ),
              itemCount: filtered.length,
              itemBuilder: (context, index) {
                final playlist = filtered[index];
                return LibraryPlaylistCard(
                  playlist: playlist,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => PlaylistDetailPage(playlist: playlist),
                    ),
                  ),
                  onPlay: () => widget.onPlayPlaylist(playlist),
                  onRename: () => widget.onRenamePlaylist(playlist),
                  onExport: () => widget.onExportPlaylist(playlist),
                  onDelete: () =>
                      widget.onDeletePlaylist(playlist.id, playlist.name),
                );
              },
            ),
          ),
      ],
    );
  }
}
