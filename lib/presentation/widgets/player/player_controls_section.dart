import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/player/player_bloc.dart';
import '../../blocs/player/player_event.dart';
import '../../blocs/player/player_state.dart';
import '../../theme/prism_theme.dart';
import 'player_action_bar.dart';

/// Primary playback transport controls with targeted BlocBuilder.
class PlayerControlsSection extends StatelessWidget {
  const PlayerControlsSection({super.key, this.state, this.showModes = false});

  final PlayerState? state;
  final bool showModes;

  @override
  Widget build(BuildContext context) {
    if (state != null) {
      return _InternalControls(showModes: showModes, state: state!);
    }

    return BlocBuilder<PlayerBloc, PlayerState>(
      buildWhen: (prev, curr) =>
          prev.status != curr.status ||
          prev.repeatMode != curr.repeatMode ||
          prev.isShuffleEnabled != curr.isShuffleEnabled ||
          prev.canSkipNext != curr.canSkipNext ||
          prev.canSkipPrevious != curr.canSkipPrevious ||
          prev.isBuffering != curr.isBuffering,
      builder: (context, state) =>
          _InternalControls(showModes: showModes, state: state),
    );
  }
}

class _InternalControls extends StatelessWidget {
  const _InternalControls({required this.state, required this.showModes});
  final bool showModes;

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: showModes ? 8 : 24),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          if (showModes) PlayerActionBar.shuffleButton(context, state),
          IconButton(
            tooltip: 'Previous Track',
            onPressed: state.canSkipPrevious
                ? () => context.read<PlayerBloc>().add(const PreviousEvent())
                : null,
            iconSize: 30,
            icon: const Icon(Icons.skip_previous_rounded),
          ),
          PlayerPlayPauseButton(state: state),
          IconButton(
            tooltip: 'Next Track',
            onPressed: state.canSkipNext
                ? () => context.read<PlayerBloc>().add(const NextEvent())
                : null,
            iconSize: 30,
            icon: const Icon(Icons.skip_next_rounded),
          ),
          if (showModes) PlayerActionBar.repeatButton(context, state),
        ],
      ),
    );
  }
}

/// Dynamic play, pause, buffering, and retry button.
class PlayerPlayPauseButton extends StatelessWidget {
  const PlayerPlayPauseButton({super.key, required this.state});

  final PlayerState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPlaying = state.isPlaying || state.isBuffering;
    final isError = state.status == PlayerStatus.error;
    final isCompleted = state.status == PlayerStatus.completed;

    return Semantics(
      button: true,
      label: isError
          ? 'Retry'
          : (isCompleted ? 'Replay' : (isPlaying ? 'Pause' : 'Play')),
      child: GestureDetector(
        onTap: () {
          if (isCompleted) {
            final replaySong = state.queue.isNotEmpty
                ? state.queue.first
                : state.currentSong;
            if (replaySong != null) {
              context.read<PlayerBloc>().add(
                PlaySongEvent(
                  song: replaySong,
                  queue: state.queue,
                  queueIndex: 0,
                ),
              );
            }
          } else {
            context.read<PlayerBloc>().add(
              isPlaying ? const PauseEvent() : const ResumeEvent(),
            );
          }
        },
        child: AnimatedContainer(
          duration: PrismMotion.fast,
          curve: PrismMotion.curve,
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(
              isPlaying ? PrismRadius.lg : PrismRadius.pill,
            ),
            color: scheme.primary,
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: .28),
                blurRadius: 14,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Icon(
            isError
                ? Icons.refresh_rounded
                : (isCompleted
                      ? Icons.replay_rounded
                      : (isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded)),
            size: 32,
            color: scheme.onPrimary,
          ),
        ),
      ),
    );
  }
}
