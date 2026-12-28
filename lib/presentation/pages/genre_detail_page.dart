import 'package:flutter/material.dart';
import '../../core/services/genre_service.dart';
import '../theme/prism_theme.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_states.dart';
import 'curated_playlist_page.dart';
import '../widgets/prism/record_landscape.dart';
import '../../core/di/injection.dart';
import '../../domain/entities/song.dart';
import '../../domain/repositories/music_repository.dart';
import '../widgets/prism/collection_stage.dart';

/// Page displaying curated playlists and tracks for a selected music genre or mood.
class GenreDetailPage extends StatefulWidget {
  final MusicGenre genre;

  const GenreDetailPage({super.key, required this.genre});

  @override
  State<GenreDetailPage> createState() => _GenreDetailPageState();
}

class _GenreDetailPageState extends State<GenreDetailPage> {
  MusicGenre get genre => widget.genre;
  List<Song> songs = [];
  bool loading = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!getIt.isRegistered<MusicRepository>() || loading) return;
    setState(() => loading = true);
    try {
      final result = await getIt<MusicRepository>().searchSongs(
        '${genre.name} music',
        limit: 12,
        filter: 'songs',
      );
      if (mounted) {
        setState(() => songs = result.fold((_) => [], (list) => list));
      }
    } catch (_) {
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              title: Text(genre.isMood ? 'Mood' : 'Genre'),
            ),
            SliverToBoxAdapter(
              child: CollectionStage(
                title: genre.name,
                label: genre.isMood ? 'Mood' : 'Genre',
                portrait: true,
                subtitle: genre.description,
                tint: genre.gradient.first,
                songs: const [],
                heroTag: 'genre_${genre.id}',
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      'Curated Playlists',
                      style: theme.textTheme.titleLarge,
                    ),
                    Text(
                      '${genre.playlistCount} available',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            if (genre.playlists.isEmpty)
              SliverToBoxAdapter(
                child: PrismEmptyState(
                  icon: Icons.queue_music_rounded,
                  message: 'No playlists available',
                  hint: 'No curated playlists found for ${genre.name}.',
                  actionLabel: 'Go back',
                  onAction: () => Navigator.maybePop(context),
                ),
              ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList.builder(
                itemCount: genre.playlists.length,
                itemBuilder: (_, i) {
                  final item = genre.playlists[i];
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 6,
                    ),
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(PrismRadius.sm),
                      child: SizedBox.square(
                        dimension: 56,
                        child: RecordLandscape(
                          seed: item.id.hashCode,
                          hue: item.gradient.first,
                        ),
                      ),
                    ),
                    title: Text(item.name),
                    subtitle: Text(item.category),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CuratedPlaylistPage(playlist: item),
                      ),
                    ),
                  );
                },
              ),
            ),
            SliverToBoxAdapter(
              child: ListTile(
                title: Text(
                  'Explore tracks',
                  style: theme.textTheme.titleLarge,
                ),
                trailing: loading
                    ? const CircularProgressIndicator()
                    : songs.isEmpty
                    ? IconButton(
                        tooltip: 'Retry',
                        icon: const Icon(Icons.refresh_rounded),
                        onPressed: _load,
                      )
                    : IconButton.filled(
                        tooltip: 'Play tracks',
                        onPressed: () => playCollection(context, songs),
                        icon: const Icon(Icons.play_arrow_rounded),
                      ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 30),
              sliver: SliverList.builder(
                itemCount: songs.length,
                itemBuilder: (_, i) => CollectionTrack(songs: songs, index: i),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
