import 'dart:async';
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/services/settings_service.dart';
import '../../../core/utils/palette_generator.dart';
import '../../../domain/entities/song.dart';
import '../../blocs/player/player.dart';
import '../../blocs/library/library.dart' hide DownloadSongEvent;
import '../../theme/prism_theme.dart';
import 'prism_artwork.dart';
import 'prism_song_tile.dart';
import 'record_landscape.dart';

/// Freeze the viewed order at the time of the tap, including repeated songs.
void playCollection(
  BuildContext context,
  List<Song> songs, {
  int index = 0,
  bool shuffle = false,
}) {
  if (index < 0 || index >= songs.length) return;
  final queue = List<Song>.of(songs);
  if (shuffle) queue.shuffle();
  context.read<PlayerBloc>().add(
    PlaySongEvent(song: queue[index], queue: queue, queueIndex: index),
  );
}

String trackSummary(List<Song> songs) {
  final seconds = songs.fold<int>(0, (n, s) => n + s.duration.inSeconds);
  final minutes = seconds ~/ 60;
  final count = '${songs.length} ${songs.length == 1 ? 'track' : 'tracks'}';
  if (songs.isEmpty || songs.any((s) => s.duration.inSeconds <= 0)) {
    return count;
  }
  final time = minutes >= 60
      ? '${minutes ~/ 60} hr ${minutes % 60} min'
      : minutes > 0
      ? '$minutes min'
      : '$seconds sec';
  return '$count  \u00b7  $time';
}

class CollectionTrack extends StatelessWidget {
  const CollectionTrack({super.key, required this.songs, required this.index});
  final List<Song> songs;
  final int index;
  @override
  Widget build(BuildContext context) {
    final s = songs[index];
    final playing = context.select<PlayerBloc, (bool, bool)>((b) {
      final current = b.state;
      final matches = current.currentSong?.playableId == s.playableId;
      final sameOrder =
          current.queue.length >= songs.length &&
          current.queueIndex >= 0 &&
          current.queueIndex < songs.length &&
          songs[current.queueIndex].playableId == s.playableId;
      return (
        matches && (!sameOrder || current.queueIndex == index),
        matches && !current.isPlaying,
      );
    });
    final offline = context.select<LibraryBloc, bool>(
      (b) =>
          b.state.isSongDownloaded(s.playableId) ||
          b.state.isSongDownloaded(s.id),
    );
    return PrismSongTile(
      song: s,
      index: index,
      numbered: true,
      isPlaying: playing.$1,
      isPlayingPaused: playing.$2,
      isDownloaded: offline,
      onTap: () => playCollection(context, songs, index: index),
    );
  }
}

class CollectionStage extends StatefulWidget {
  const CollectionStage({
    super.key,
    required this.title,
    required this.label,
    required this.songs,
    this.artwork,
    this.covers = const [],
    this.subtitle,
    this.onSubtitle,
    this.meta,
    this.tint,
    this.extra,
    this.portrait = false,
    this.heroTag,
    this.album = false,
    this.media,
    this.onPlay,
    this.onShuffle,
    this.playLabel = 'Play All',
    this.actions = const [],
  });
  final String title, label, playLabel;
  final String? artwork, subtitle, meta, heroTag;
  final List<Song> songs;
  final List<String> covers;
  final Color? tint;
  final bool portrait, album;
  final Widget? extra, media;
  final VoidCallback? onSubtitle, onPlay, onShuffle;
  final List<Widget> actions;
  @override
  State<CollectionStage> createState() => _CollectionStageState();
}

class _CollectionStageState extends State<CollectionStage> {
  static final _colors = <String, Future<Color?>>{};
  String get _url =>
      [
        widget.artwork,
        ...widget.covers,
        ...widget.songs.take(8).map((s) => s.thumbnailUrl),
      ].whereType<String>().where((s) => s.trim().isNotEmpty).firstOrNull ??
      '';
  static Future<Color?> _extract(String url) async {
    try {
      final palette = await PaletteGenerator.fromImageProvider(
        ResizeImage(CachedNetworkImageProvider(url), width: 80),
        maximumColorCount: 8,
      ).timeout(const Duration(seconds: 4));
      return palette.vibrantColor?.color ?? palette.dominantColor?.color;
    } catch (_) {
      unawaited(_colors.remove(url));
      return null;
    }
  }

  Future<Color?>? _palette(String url) {
    if (!SettingsService.instance.dynamicAccent ||
        !url.startsWith('https://')) {
      return null;
    }
    if (_colors.length >= 36 && !_colors.containsKey(url)) {
      unawaited(_colors.remove(_colors.keys.first));
    }
    return _colors.putIfAbsent(url, () => _extract(url));
  }

  @override
  Widget build(BuildContext context) {
    final url = _url;
    return FutureBuilder<Color?>(
      key: ValueKey(url),
      future: _palette(url),
      builder: (context, snapshot) {
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final dynamicColor = SettingsService.instance.dynamicAccent;
        final seed = dynamicColor ? snapshot.data ?? widget.tint : null;
        final tonal = seed == null
            ? scheme
            : ColorScheme.fromSeed(
                seedColor: seed,
                brightness: theme.brightness,
              );
        final accent = tonal.primary;
        final surface = scheme.surface;
        final portrait = widget.portrait;
        final width = MediaQuery.sizeOf(context).width;
        final size = (width * (widget.album ? .49 : .39)).clamp(116.0, 206.0);
        final covers = widget.covers
            .where((u) => u.isNotEmpty && u != url)
            .toSet()
            .take(2)
            .toList();
        Widget cover(String image) => image.isEmpty
            ? RecordLandscape(seed: widget.title.hashCode, hue: accent)
            : PrismArtwork(
                url: image,
                borderRadius: PrismRadius.md,
                type: widget.album ? ArtworkType.album : ArtworkType.playlist,
              );
        final art = Container(
          width: size,
          height: size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(PrismRadius.md),
            boxShadow: [
              BoxShadow(
                color: PrismColors.scrimHeavy.withValues(alpha: .3),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: widget.media == null
              ? cover(url)
              : FittedBox(fit: BoxFit.cover, child: widget.media!),
        );
        final info = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.label.toUpperCase(),
              style: PrismText.overline(
                context,
              )?.copyWith(color: accent, letterSpacing: 2),
            ),
            const SizedBox(height: 5),
            Text(
              widget.title,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style:
                  (portrait
                          ? theme.textTheme.displaySmall
                          : theme.textTheme.headlineLarge)
                      ?.copyWith(
                        fontFamily: 'serif',
                        height: 1.05,
                        letterSpacing: -.7,
                      ),
            ),
            if (widget.subtitle?.isNotEmpty == true)
              InkWell(
                onTap: widget.onSubtitle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          widget.subtitle!,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (widget.onSubtitle != null)
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: PrismIconSize.md,
                        ),
                    ],
                  ),
                ),
              ),
            if (widget.meta != null || widget.songs.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  widget.meta ?? trackSummary(widget.songs),
                  style: PrismText.tabular(
                    theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            if (widget.extra != null) widget.extra!,
          ],
        );
        final stack = SizedBox(
          height: size + 20,
          width: size * 1.65,
          child: Stack(
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < covers.length; i++)
                Transform.translate(
                  offset: Offset((i == 0 ? -1 : 1) * size * .37, 3),
                  child: Transform.rotate(
                    angle: i == 0 ? -.17 : .17,
                    child: SizedBox.square(
                      dimension: size * .85,
                      child: cover(covers[i]),
                    ),
                  ),
                ),
              art,
            ],
          ),
        );
        return AnimatedContainer(
          duration: PrismMotion.slowOf(context),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color.alphaBlend(accent.withValues(alpha: .26), surface),
                surface,
              ],
            ),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRect(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (url.isNotEmpty)
                        if (portrait)
                          Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              width: double.infinity,
                              height: 320,
                              child: Hero(
                                tag:
                                    widget.heroTag ??
                                    'portrait-${widget.title}',
                                child: PrismArtwork(
                                  url: url,
                                  type: ArtworkType.artist,
                                  borderRadius: 0,
                                ),
                              ),
                            ),
                          )
                        else
                          ImageFiltered(
                            imageFilter: ui.ImageFilter.blur(
                              sigmaX: 30,
                              sigmaY: 30,
                            ),
                            child: Opacity(
                              opacity: .22,
                              child: PrismArtwork(url: url),
                            ),
                          ),
                      if (url.isEmpty && portrait)
                        RecordLandscape(
                          seed: widget.title.hashCode,
                          hue: accent,
                        ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              surface.withValues(alpha: 0),
                              surface.withValues(alpha: portrait ? .04 : .65),
                              if (portrait) surface.withValues(alpha: .96),
                              surface,
                            ],
                            stops: portrait
                                ? const [0, .24, .55, 1]
                                : const [0, .61, 1],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20, portrait ? 225 : 10, 20, 15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (portrait)
                      info
                    else if (width >= 620)
                      Row(
                        children: [
                          stack,
                          const SizedBox(width: 20),
                          Expanded(child: info),
                        ],
                      )
                    else ...[
                      Center(child: stack),
                      const SizedBox(height: 15),
                      info,
                    ],
                    const SizedBox(height: 17),
                    if (widget.songs.isNotEmpty || widget.actions.isNotEmpty)
                      Row(
                        children: [
                          if (widget.songs.isNotEmpty) ...[
                            Expanded(
                              child: FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: accent,
                                  foregroundColor: tonal.onPrimary,
                                  minimumSize: const Size(0, 50),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                ),
                                onPressed:
                                    widget.onPlay ??
                                    () => playCollection(context, widget.songs),
                                icon: const Icon(Icons.play_arrow_rounded),
                                label: Text(
                                  widget.playLabel,
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            IconButton.filledTonal(
                              tooltip: 'Shuffle',
                              onPressed:
                                  widget.onShuffle ??
                                  () => playCollection(
                                    context,
                                    widget.songs,
                                    shuffle: true,
                                  ),
                              icon: const Icon(Icons.shuffle_rounded),
                            ),
                          ],
                          ...widget.actions,
                        ],
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
