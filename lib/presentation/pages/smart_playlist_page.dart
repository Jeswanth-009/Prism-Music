import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/di/injection.dart';
import '../../core/services/smart_playlist_service.dart';

import '../blocs/library/library_bloc.dart';
import '../blocs/library/library_event.dart';

import '../widgets/prism/collection_stage.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_sheet.dart';

import '../widgets/prism/prism_states.dart';

/// Detail page for exploring, playing, and saving dynamic smart playlists.
class SmartPlaylistPage extends StatefulWidget {
  final SmartPlaylist smartPlaylist;

  const SmartPlaylistPage({super.key, required this.smartPlaylist});

  @override
  State<SmartPlaylistPage> createState() => _SmartPlaylistPageState();
}

class _SmartPlaylistPageState extends State<SmartPlaylistPage> {
  bool _saving = false;

  late SmartPlaylist playlist = widget.smartPlaylist;
  TimeOfDay? refreshed;
  bool refreshing = false;
  int? _days;
  int _limit = 30;

  Future<void> _editRules() async {
    var days = _days;
    var limit = _limit;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, update) => AlertDialog(
          title: const Text('Tune this playlist'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (playlist.id != 'smart_recent_favorites') ...[
                const Text('Listening history'),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final d in <int?>[null, 7, 14, 30, 45, 90])
                      ChoiceChip(
                        label: Text(d == null ? 'Default' : '$d days'),
                        selected: days == d,
                        onSelected: (_) => update(() => days = d),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              const Text('Maximum tracks'),
              Wrap(
                spacing: 6,
                children: [
                  for (final n in [10, 20, 30, 50])
                    ChoiceChip(
                      label: Text('$n'),
                      selected: limit == n,
                      onSelected: (_) => update(() => limit = n),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              const Text(
                'Applies to this view. Save a copy to keep these tracks.',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Apply'),
            ),
          ],
        ),
      ),
    );
    if (result == true && mounted) await _generate(days, limit);
  }

  Future<void> _refresh() => _generate(_days, _limit);

  Future<void> _generate(int? days, int limit) async {
    if (refreshing) return;
    setState(() => refreshing = true);
    try {
      final lists = await getIt<SmartPlaylistService>().generateSmartPlaylists(
        days: days,
        limit: limit,
      );
      if (!mounted) return;
      final next = lists.where((p) => p.id == playlist.id).firstOrNull;
      if (next == null) {
        showPrismToast(context, 'No new matches for this rule');
        return;
      }
      setState(() {
        _days = days;
        _limit = limit;
        playlist = next;
        refreshed = TimeOfDay.now();
      });
    } catch (_) {
      if (mounted) showPrismToast(context, 'Could not refresh this playlist');
    } finally {
      if (mounted) setState(() => refreshing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverAppBar(
              pinned: true,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              title: const Text('Smart Playlists'),
              actions: [
                IconButton(
                  tooltip: 'Refresh rules',
                  onPressed: refreshing ? null : _refresh,
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: CollectionStage(
                label: 'Smart playlist',
                title: playlist.title,
                subtitle: playlist.description,
                songs: playlist.songs,
                covers: playlist.songs
                    .take(12)
                    .map((s) => s.thumbnailUrl)
                    .toList(),
                tint: playlist.gradientColors.firstOrNull,
                actions: [
                  IconButton.outlined(
                    icon: _saving
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(),
                          )
                        : const Icon(Icons.bookmark_add_rounded),
                    tooltip: 'Save as Static Playlist',
                    onPressed: _saving || playlist.songs.isEmpty
                        ? null
                        : _saveAsStatic,
                  ),
                ],
              ),
            ),
            SliverToBoxAdapter(
              child: ListTile(
                leading: Icon(playlist.icon),
                title: Text(playlist.ruleSummary),
                trailing: IconButton(
                  tooltip: 'Tune playlist',
                  icon: const Icon(Icons.tune_rounded),
                  onPressed: refreshing ? null : _editRules,
                ),
                subtitle: refreshed == null
                    ? null
                    : Text('Refreshed ${refreshed!.format(context)}'),
              ),
            ),
            if (playlist.songs.isEmpty)
              SliverToBoxAdapter(
                child: PrismErrorState(
                  title: 'No tracks in ${playlist.title}',
                  message: 'Keep listening to populate this playlist.',
                  onRetry: _refresh,
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 28),
                sliver: SliverList.builder(
                  itemCount: playlist.songs.length,
                  itemBuilder: (_, i) =>
                      CollectionTrack(songs: playlist.songs, index: i),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveAsStatic() async {
    setState(() => _saving = true);
    try {
      final service = getIt<SmartPlaylistService>();
      final savedPlaylist = await service.saveAsStaticPlaylist(playlist);
      if (!mounted) return;
      context.read<LibraryBloc>().add(const LoadLibraryEvent());
      showPrismToast(
        context,
        'Saved "${savedPlaylist.name}" (${savedPlaylist.trackCount} tracks) to your Library',
      );
    } catch (e) {
      if (!mounted) return;
      showPrismToast(context, 'Failed to save playlist: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
