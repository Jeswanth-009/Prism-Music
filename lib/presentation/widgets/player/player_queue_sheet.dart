import 'package:flutter/material.dart' hide RepeatMode;
import '../../../core/services/dj_sequencer_service.dart';
import '../../../domain/entities/song.dart';
import 'party_mode_sheet.dart';
import 'player_action_bar.dart';
import 'player_controls_section.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/player/player_bloc.dart';
import '../../blocs/player/player_event.dart';
import '../../blocs/player/player_state.dart';
import '../../theme/prism_theme.dart';
import '../prism/prism_artwork.dart';
import '../prism/prism_states.dart';

class PlayerQueueSheet extends StatelessWidget {
  const PlayerQueueSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (a, b) =>
          a.queue != b.queue ||
          a.currentSong != b.currentSong ||
          a.queueIndex != b.queueIndex ||
          a.autoPlay != b.autoPlay ||
          a.repeatMode != b.repeatMode ||
          a.isShuffleEnabled != b.isShuffleEnabled ||
          a.status != b.status,
      builder: (context, state) {
        if (state.queue.isEmpty) {
          return const SizedBox(
            height: 260,
            child: PrismEmptyState(
              icon: Icons.queue_music_rounded,
              message: 'Queue is empty',
            ),
          );
        }

        return SizedBox(
          height: MediaQuery.sizeOf(context).height * .82,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 4),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Text(
                          'Queue',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const Spacer(),
                        Flexible(
                          flex: 4,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: FilterChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                state.autoPlay ? 'AutoPlay On' : 'AutoPlay Off',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              avatar: Icon(
                                state.autoPlay
                                    ? Icons.all_inclusive_rounded
                                    : Icons.do_not_disturb_on_rounded,
                                size: 14,
                              ),
                              selected: state.autoPlay,
                              onSelected: (_) => context.read<PlayerBloc>().add(
                                const ToggleAutoPlayEvent(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Text(
                            'Up next · ${(state.queue.length - state.queueIndex - 1).clamp(0, state.queue.length)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ),
                        if (state.queue.length - (state.queueIndex + 1) >= 2)
                          IconButton(
                            icon: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 20,
                            ),
                            tooltip: 'Smart Mix Order',
                            onPressed: () async {
                              final bloc = context.read<PlayerBloc>();
                              final messenger = ScaffoldMessenger.maybeOf(
                                context,
                              );
                              final startIdx = (state.queueIndex + 1).clamp(
                                0,
                                state.queue.length,
                              );
                              final upcoming = state.queue.sublist(startIdx);
                              if (upcoming.length < 2) return;
                              final optimized = await DjSequencerService()
                                  .optimizeSetOrder(upcoming);
                              final working = List<Song>.from(upcoming);
                              for (
                                int target = 0;
                                target < optimized.length;
                                target++
                              ) {
                                final currentPos = working.indexWhere(
                                  (s) => s.id == optimized[target].id,
                                );
                                if (currentPos != -1 && currentPos != target) {
                                  final moved = working.removeAt(currentPos);
                                  working.insert(target, moved);
                                  bloc.add(
                                    ReorderQueueEvent(
                                      oldIndex: startIdx + currentPos,
                                      newIndex: startIdx + target,
                                    ),
                                  );
                                }
                              }
                              messenger?.showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Queue ordered for smoother transitions',
                                  ),
                                  duration: Duration(seconds: 2),
                                ),
                              );
                            },
                          ),
                        IconButton(
                          icon: const Icon(Icons.celebration_rounded, size: 20),
                          tooltip: 'Party Mode',
                          onPressed: () => PartyModeSheet.show(context),
                        ),
                        TextButton(
                          onPressed: () {
                            context.read<PlayerBloc>().add(
                              const ClearQueueEvent(),
                            );
                            Navigator.pop(context);
                          },
                          child: const Text('Clear'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (MediaQuery.sizeOf(context).height > 480)
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    PlayerActionBar.repeatButton(context, state),
                    PlayerActionBar.shuffleButton(context, state),
                    const Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: SizedBox(
                          width: 250,
                          child: PlayerControlsSection(),
                        ),
                      ),
                    ),
                  ],
                ),
              Expanded(
                child: ReorderableListView.builder(
                  itemCount: state.queue.length,
                  buildDefaultDragHandles: false,
                  padding: const EdgeInsets.only(bottom: 24),
                  proxyDecorator: (child, index, animation) => AnimatedBuilder(
                    animation: animation,
                    builder: (context, _) => Material(
                      elevation: 8,
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(PrismRadius.md),
                      child: child,
                    ),
                  ),
                  onReorder: (oldIndex, newIndex) {
                    if (oldIndex < newIndex) newIndex -= 1;
                    context.read<PlayerBloc>().add(
                      ReorderQueueEvent(oldIndex: oldIndex, newIndex: newIndex),
                    );
                  },
                  itemBuilder: (context, index) {
                    final song = state.queue[index];
                    final isPlaying = index == state.queueIndex;

                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(PrismRadius.md),
                      ),
                      tileColor: isPlaying
                          ? Theme.of(context).colorScheme.primaryContainer
                                .withValues(alpha: .54)
                          : null,
                      key: ValueKey('${song.playableId}_$index'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      leading: SizedBox.square(
                        dimension: 46,
                        child: PrismArtwork(
                          url: song.thumbnailUrl,
                          borderRadius: PrismRadius.sm,
                        ),
                      ),
                      title: Text(
                        song.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: isPlaying
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isPlaying
                              ? Theme.of(context).colorScheme.primary
                              : null,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          if (song.recommendationReason != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                song.recommendationReason!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.labelSmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.primary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 10,
                                    ),
                              ),
                            ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isPlaying)
                            Padding(
                              padding: const EdgeInsets.only(right: 10),
                              child: Icon(
                                Icons.graphic_eq_rounded,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20,
                              ),
                            )
                          else
                            PopupMenuButton<String>(
                              icon: const Icon(
                                Icons.more_vert_rounded,
                                size: 18,
                              ),
                              tooltip: 'Song options',
                              onSelected: (value) {
                                if (value == 'not_interested') {
                                  context.read<PlayerBloc>().add(
                                    MarkSongNotInterestedEvent(song),
                                  );
                                } else if (value == 'remove') {
                                  context.read<PlayerBloc>().add(
                                    RemoveFromQueueEvent(index),
                                  );
                                }
                              },
                              itemBuilder: (context) => [
                                const PopupMenuItem(
                                  value: 'not_interested',
                                  child: Row(
                                    children: [
                                      Icon(Icons.thumb_down_outlined, size: 18),
                                      SizedBox(width: 8),
                                      Text('Not interested'),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'remove',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.remove_circle_outline_rounded,
                                        size: 18,
                                      ),
                                      SizedBox(width: 8),
                                      Text('Remove from queue'),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ReorderableDragStartListener(
                            index: index,
                            child: const Icon(
                              Icons.drag_handle_rounded,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                      onTap: isPlaying
                          ? null
                          : () {
                              Navigator.pop(context);
                              context.read<PlayerBloc>().add(
                                PlaySongEvent(
                                  song: song,
                                  queue: state.queue,
                                  queueIndex: index,
                                ),
                              );
                            },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
