import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/services/daily_mix_service.dart';
import '../blocs/player/player_bloc.dart';
import '../blocs/player/player_event.dart';
import '../blocs/player/player_state.dart';

import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_collection_header.dart';
import '../widgets/prism/prism_song_tile.dart';

/// Dedicated page showing an on-device Daily Mix with tracklist and transport controls
class DailyMixPage extends StatelessWidget {
  final DailyMix mix;

  const DailyMixPage({super.key, required this.mix});

  void _play(BuildContext context, int index) {
    context.read<PlayerBloc>().add(
      PlaySongEvent(
        song: mix.songs[index],
        queue: mix.songs,
        queueIndex: index,
      ),
    );
  }

  void _playShuffled(BuildContext context) {
    if (mix.songs.isEmpty) return;
    final shuffled = [...mix.songs]..shuffle();
    context.read<PlayerBloc>().add(
      PlaySongEvent(song: shuffled.first, queue: shuffled, queueIndex: 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      appBar: AppBar(
        title: Text(mix.title),
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: PrismCollectionHeader(
              title: mix.title,
              badge: 'Made for you',
              subtitle: mix.subtitle,
              metadata: '${mix.songs.length} tracks · Mixed on this device',
              artworkUrl: mix.artworkUrls.firstOrNull,
              icon: Icons.auto_awesome_rounded,
              iconColor: mix.primaryAccent,
              onPlayAll: mix.songs.isEmpty ? null : () => _play(context, 0),
              onShuffle: mix.songs.isEmpty
                  ? null
                  : () => _playShuffled(context),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 32),
            sliver: SliverList.builder(
              itemCount: mix.songs.length,
              itemBuilder: (context, index) {
                final song = mix.songs[index];
                return BlocBuilder<PlayerBloc, PlayerState>(
                  buildWhen: (prev, curr) =>
                      (prev.currentSong?.id == song.id) !=
                          (curr.currentSong?.id == song.id) ||
                      (prev.isPlaying != curr.isPlaying &&
                          curr.currentSong?.id == song.id),
                  builder: (context, playerState) {
                    return PrismSongTile(
                      song: song,
                      numbered: true,
                      index: index,
                      showOverflowAction: true,
                      isPlaying: playerState.currentSong?.id == song.id,
                      isPlayingPaused: !playerState.isPlaying,
                      onTap: () => _play(context, index),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
