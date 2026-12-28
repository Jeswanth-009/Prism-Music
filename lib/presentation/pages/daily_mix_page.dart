import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/services/daily_mix_service.dart';
import '../../domain/entities/playlist.dart';
import '../blocs/library/library.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/collection_stage.dart';
import '../widgets/prism/prism_sheet.dart';
import 'artist_page.dart';

class DailyMixPage extends StatefulWidget {
  final DailyMix mix;
  const DailyMixPage({super.key, required this.mix});
  @override
  State<DailyMixPage> createState() => _DailyMixPageState();
}

class _DailyMixPageState extends State<DailyMixPage> {
  late DailyMix mix = widget.mix;
  void _refresh() {
    final library = context.read<LibraryBloc>().state;
    final mixes = DailyMixService.instance.generateDailyMixes(
      history: library.history,
      likedSongs: library.likedSongs,
      seedTracks: widget.mix.songs,
    );
    final next = mixes.where((m) => m.id == mix.id).firstOrNull;
    if (next == null || next.songs.isEmpty) {
      showPrismToast(context, 'Keep listening to refresh this mix');
      return;
    }
    setState(() => mix = next);
  }

  @override
  Widget build(BuildContext context) {
    final songs = mix.songs;
    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: Theme.of(context).scaffoldBackgroundColor,
            title: const Text('Made for you'),
            actions: [
              IconButton(
                tooltip: 'Refresh mix',
                icon: const Icon(Icons.refresh_rounded),
                onPressed: _refresh,
              ),
              IconButton(
                tooltip: 'Save a copy',
                icon: const Icon(Icons.bookmark_add_rounded),
                onPressed: songs.isEmpty
                    ? null
                    : () {
                        final now = DateTime.now();
                        context.read<LibraryBloc>().add(
                          SavePlaylistEvent(
                            Playlist(
                              id: 'mix_${now.microsecondsSinceEpoch}',
                              name: mix.title,
                              description: mix.subtitle,
                              songs: List.of(songs),
                              trackCount: songs.length,
                              isUserCreated: true,
                              createdAt: now,
                            ),
                          ),
                        );
                        showPrismToast(
                          context,
                          'Saving a copy of ${mix.title}',
                        );
                      },
              ),
            ],
          ),
          SliverToBoxAdapter(
            child: CollectionStage(
              label: 'Mixed on this device',
              title: mix.title,
              subtitle: mix.subtitle,
              songs: songs,
              covers: mix.artworkUrls,
              tint: mix.primaryAccent,
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Based on your listening, likes and discovery picks',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final a in mix.topArtists.toSet().take(4))
                        ActionChip(
                          label: Text(a),
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ArtistPage(artistName: a),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 28),
            sliver: SliverList.builder(
              itemCount: songs.length,
              itemBuilder: (_, i) => CollectionTrack(songs: songs, index: i),
            ),
          ),
        ],
      ),
    );
  }
}
