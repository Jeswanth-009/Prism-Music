import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:share_plus/share_plus.dart';

import '../../domain/entities/song.dart';
import '../../domain/entities/user_profile.dart';
import '../../core/di/injection.dart';
import '../../core/utils/logger.dart';
import '../../core/services/lastfm_service.dart';
import '../../core/services/local_backup_service.dart';
import '../../core/services/permission_service.dart';
import '../../core/services/recommendation_service.dart';
import '../../core/services/settings_service.dart';
import '../../core/services/settings_backup_service.dart';
import '../../core/services/storage_service.dart';
import '../../core/services/audio_player_service.dart';
import '../../core/services/queue_persistence_service.dart';
import '../../core/services/user_profile_service.dart';
import '../../core/services/crash_reporting_service.dart';
import '../../core/services/kids_mode_service.dart';
import '../widgets/profile/profile_switcher_sheet.dart';
import '../../core/localization/prism_localizations.dart';
import '../../core/utils/formatters.dart';
import '../../core/services/app_update_service.dart';
import '../widgets/dialogs/prism_update_dialog.dart';

import '../blocs/theme/theme_bloc.dart';
import '../theme/prism_theme.dart';
import '../blocs/theme/theme_event.dart';
import '../blocs/theme/theme_state.dart';
import '../blocs/player/player_bloc.dart';
import '../blocs/player/player_event.dart';
import '../blocs/player/player_state.dart';

import 'downloads_page.dart';
import '../widgets/equalizer/equalizer_bottom_sheet.dart';
import '../widgets/player/mini_player.dart';
import '../widgets/prism/prism_artwork.dart';
import '../widgets/prism/prism_dialog.dart';
import '../widgets/prism/prism_glass_surface.dart';
import '../widgets/prism/prism_sheet.dart';
import '../widgets/prism/prism_states.dart';
import '../widgets/settings/about_diagnostics_sheet.dart';
import '../widgets/settings/portable_backup_sheet.dart';
import '../widgets/settings/setting_row.dart';
import '../widgets/settings/setting_section_card.dart';
import '../widgets/settings/country_selection_sheet.dart';
import '../widgets/settings/settings_dialogs.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  static final RegExp _kidsPinRegex = RegExp(r'^\d{4}$');

  late final LastFmService _lastFmService = getIt.isRegistered<LastFmService>()
      ? getIt<LastFmService>()
      : LastFmService();
  final SettingsService _settingsService = SettingsService.instance;
  RecommendationService? _recommendationService;

  bool _isInitialized = false;
  bool _hasInitialized = false;
  String? _initError;
  bool _fastStartEnabled = true;
  bool _autoBackupEnabled = true;
  bool _sharedBackupEnabled = false;
  int _prefetchLookahead = 1;
  String _appVersion = 'Loading...';
  bool _isCheckingUpdate = false;
  BackupSnapshotInfo? _latestBackupInfo;
  String? _cacheUsageSubtitle;
  bool? _isBatteryOptimizationIgnored;
  int _crashReportCount = 0;

  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

  static const List<String> _categories = [
    'All',
    'Audio & DSP',
    'App Experience',
    'Downloads & Storage',
    'Kids & Safety',
    'Account & Services',
    'Connected Devices',
    'Backup & Privacy',
    'About',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hasInitialized) {
      _hasInitialized = true;
      unawaited(_initialize());
    }
  }

  Future<void> _initialize() async {
    try {
      await _lastFmService.initialize();
      await _settingsService.initialize();
      _fastStartEnabled = _settingsService.fastStartEnabled;
      _autoBackupEnabled = _settingsService.autoBackupEnabled;
      _sharedBackupEnabled = _settingsService.sharedBackupEnabled;
      _prefetchLookahead = _settingsService.prefetchLookahead;
      _recommendationService = getIt<RecommendationService>();
      _crashReportCount = CrashReportingService.instance.getReports().length;
      if (!kIsWeb && Platform.isAndroid) {
        _isBatteryOptimizationIgnored =
            await PermissionService.hasIgnoreBatteryOptimizations();
      }

      final packageInfo = await PackageInfo.fromPlatform();
      _appVersion = '${packageInfo.version}+${packageInfo.buildNumber}';
      _latestBackupInfo =
          await LocalBackupService.instance.getLatestBackupInfo();
      await _refreshStorageInfo();

      if (mounted) setState(() {});
    } catch (e) {
      logError('SettingsPage initialization error', e);
      _initError = e.toString();
      _recommendationService = null;
    }
    if (mounted) setState(() => _isInitialized = true);
  }

  Future<void> _refreshStorageInfo() async {
    try {
      final breakdown = await StorageService.instance.getStorageBreakdown();
      if (mounted) {
        setState(() {
          _cacheUsageSubtitle =
              '${Formatters.formatBytes(breakdown.cacheBytes)} temporary files';
        });
      }
    } catch (_) {}
  }

  Future<void> _refreshBackupInfo() async {
    final info = await LocalBackupService.instance.getLatestBackupInfo();
    if (mounted) setState(() => _latestBackupInfo = info);
  }

  Future<void> _exportBackup() async {
    final file = await LocalBackupService.instance.getBackupFileForExport();
    if (!mounted) return;
    if (file == null) {
      showPrismToast(context, 'Unable to create backup for export');
      return;
    }
    try {
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        subject: 'Prism Music Backup',
        text: 'Prism Music library backup (${_formatBackupDate(DateTime.now())})',
      );
      if (mounted) {
        showPrismToast(context, 'Backup ready for export');
      }
    } catch (e) {
      if (mounted) {
        showPrismToast(context, 'Export failed: $e');
      }
    }
  }

  Future<void> _exportSettings() async {
    final jsonStr = SettingsBackupService.instance.exportSettingsToJson();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Export App Settings'),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Your current settings and preferences have been packaged into portable JSON:'),
              const SizedBox(height: 12),
              Container(
                height: 140,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    jsonStr,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: jsonStr));
              if (ctx.mounted && mounted) {
                Navigator.of(ctx).pop();
                showPrismToast(context, 'Settings JSON copied to clipboard');
              }
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy JSON'),
          ),
          FilledButton.icon(
            onPressed: () async {
              Navigator.pop(ctx);
              await Share.share(
                jsonStr,
                subject: 'Prism Music Settings Backup',
              );
            },
            icon: const Icon(Icons.share_rounded, size: 18),
            label: const Text('Share'),
          ),
        ],
      ),
    );
  }

  Future<void> _importSettings() async {
    final textController = TextEditingController();
    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Import App Settings'),
          content: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Paste your settings backup JSON below to restore preferences across devices:'),
                const SizedBox(height: 12),
                TextField(
                  controller: textController,
                  maxLines: 6,
                  decoration: InputDecoration(
                    hintText: 'Paste settings JSON here',
                    border: const OutlineInputBorder(),
                    filled: true,
                    fillColor: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                  ),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final raw = textController.text.trim();
                if (raw.isEmpty) return;
                final result = await SettingsBackupService.instance.importSettingsFromJson(raw);
                if (ctx.mounted && mounted) {
                  Navigator.of(ctx).pop();
                  if (result.isSuccess) {
                    showPrismToast(context, 'Restored ${result.restoredCount} settings successfully!');
                    setState(() {});
                  } else {
                    showPrismToast(context, 'Import failed: ${result.error}');
                  }
                }
              },
              child: const Text('Restore Settings'),
            ),
          ],
        ),
      );
    } finally {
      textController.dispose();
    }
  }

  void _confirmAndDeleteBackup() {
    showPrismConfirmDialog(
      context: context,
      title: 'Delete Backups',
      message: 'Are you sure you want to delete all stored backup snapshot files from this device? This action cannot be undone.',
      confirmLabel: 'Delete',
      isDestructive: true,
      onConfirm: () async {
        final count = await LocalBackupService.instance.deleteBackupFiles();
        if (!mounted) return;
        showPrismToast(context, count > 0 ? 'Deleted $count backup files' : 'No backup files were found');
        await _refreshBackupInfo();
      },
    );
  }

  String _formatBackupDate(DateTime dt) {
    final local = dt.toLocal();
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$month-$day $hour:$minute';
  }

  Future<void> _showAppLanguageDialog() async {
    final currentCode = _settingsService.appLanguage;
    final selected = await showDialog<String>(
      context: context,
      builder: (dialogCtx) => SimpleDialog(
        title: const Text('Select App Language'),
        children: supportedPrismLanguages.map((lang) {
          final isSelected = lang.code == currentCode;
          return SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogCtx, lang.code),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lang.nativeName,
                      style: TextStyle(
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.normal,
                      ),
                    ),
                    Text(
                      lang.englishName,
                      style: TextStyle(
                        fontSize: 12,
                        color:
                            Theme.of(dialogCtx).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                if (isSelected)
                  Icon(
                    Icons.check_rounded,
                    color: Theme.of(dialogCtx).colorScheme.primary,
                  ),
              ],
            ),
          );
        }).toList(),
      ),
    );

    if (selected != null) {
      await _settingsService.setAppLanguage(selected);
      if (!mounted) return;
      setState(() {});
      showPrismToast(
        context,
        'App language set to ${supportedPrismLanguages.firstWhere((l) => l.code == selected).nativeName}',
      );
    }
  }

  void _forceRebuild() {
    if (mounted) setState(() {});
  }

  void _showStorageQuotaDialog(BuildContext context) {
    final options = [
      (0, 'Unlimited'),
      (1024, '1 GB'),
      (2048, '2 GB'),
      (5120, '5 GB'),
      (10240, '10 GB'),
    ];

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Download Storage Quota'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: options.map((opt) {
            final isSelected = _settingsService.downloadStorageQuotaMB == opt.$1;
            return ListTile(
              title: Text(opt.$2),
              trailing: isSelected ? const Icon(Icons.check_rounded) : null,
              onTap: () async {
                await _settingsService.setDownloadStorageQuotaMB(opt.$1);
                if (mounted) setState(() {});
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            );
          }).toList(),
        ),
      ),
    );
  }

  void _showCrashLogsSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        final reports = CrashReportingService.instance.getReports();
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.9,
          minChildSize: 0.4,
          builder: (sheetCtx, scrollController) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.bug_report_outlined),
                      const SizedBox(width: 8),
                      Text(
                        'Local Diagnostic Logs',
                        style: Theme.of(ctx).textTheme.titleMedium,
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Copy all logs',
                        icon: const Icon(Icons.copy_rounded, size: 20),
                        onPressed: () {
                          Clipboard.setData(
                            ClipboardData(
                              text: CrashReportingService.instance.exportReportsAsText(),
                            ),
                          );
                          showPrismToast(ctx, 'Diagnostic logs copied');
                        },
                      ),
                      IconButton(
                        tooltip: 'Clear logs',
                        icon: const Icon(Icons.delete_outline_rounded, size: 20),
                        onPressed: () async {
                          await CrashReportingService.instance.clearReports();
                          if (ctx.mounted) {
                            Navigator.of(ctx).pop();
                            showPrismToast(ctx, 'Crash logs cleared');
                          }
                          if (mounted) setState(() => _crashReportCount = 0);
                        },
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: reports.isEmpty
                        ? const Center(
                            child: Text(
                              'No diagnostic crash logs recorded.\nYour app is running smoothly.',
                              textAlign: TextAlign.center,
                            ),
                          )
                        : ListView.separated(
                            controller: scrollController,
                            itemCount: reports.length,
                            separatorBuilder: (_, __) => const Divider(),
                            itemBuilder: (_, idx) {
                              final r = reports[idx];
                              return ListTile(
                                dense: true,
                                title: Text(
                                  r.error,
                                  style: const TextStyle(fontWeight: FontWeight.w600),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${r.timestamp.toLocal().toString().split('.').first} · ${r.osPlatform}\n${r.stackTrace}',
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                onTap: () {
                                  showDialog(
                                    context: ctx,
                                    builder: (dCtx) => AlertDialog(
                                      title: Text(r.error),
                                      content: SingleChildScrollView(
                                        child: Text(r.stackTrace),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () {
                                            Clipboard.setData(
                                              ClipboardData(
                                                text: '${r.error}\n\n${r.stackTrace}',
                                              ),
                                            );
                                            Navigator.of(dCtx).pop();
                                            showPrismToast(ctx, 'Copied to clipboard');
                                          },
                                          child: const Text('Copy'),
                                        ),
                                        TextButton(
                                          onPressed: () => Navigator.of(dCtx).pop(),
                                          child: const Text('Close'),
                                        ),
                                      ],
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
      },
    );
  }

  bool _shouldShowSection(String categoryName, List<String> keywords) {
    if (_searchQuery.isNotEmpty) {
      if (categoryName.toLowerCase().contains(_searchQuery)) return true;
      for (final kw in keywords) {
        if (kw.toLowerCase().contains(_searchQuery)) return true;
      }
      return false;
    }
    if (_selectedCategory == 'All') return true;
    return _selectedCategory == categoryName;
  }

  Future<String?> _promptParentPin(String title) async {
    final kids = KidsModeService.instance;
    if (kids.isLockedOut) {
      if (mounted) {
        showPrismToast(
          context,
          'Too many attempts. Try again in ${kids.remainingLockout.inSeconds}s.',
        );
      }
      return null;
    }
    final pinController = TextEditingController();
    try {
      return await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: TextField(
            controller: pinController,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            autofocus: true,
            decoration: const InputDecoration(
              hintText: '4-digit PIN',
              counterText: '',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final pin = pinController.text.trim();
                if (!_kidsPinRegex.hasMatch(pin)) {
                  showPrismToast(ctx, 'PIN must be exactly 4 digits');
                  return;
                }
                Navigator.pop(ctx, pin);
              },
              child: const Text('Confirm'),
            ),
          ],
        ),
      );
    } finally {
      pinController.dispose();
    }
  }

  Future<void> _toggleKidsMode(bool enable) async {
    final kids = KidsModeService.instance;
    if (enable) {
      if (!kids.hasPin) {
        await _showKidsPinDialog(onSuccess: () {
          setState(() {});
          showPrismToast(context, 'Kids Mode enabled');
        });
      } else {
        await kids.setKidsModeEnabled(true);
        setState(() {});
        if (mounted) showPrismToast(context, 'Kids Mode enabled');
      }
    } else {
      if (kids.hasPin) {
        if (kids.isLockedOut) {
          if (mounted) {
            showPrismToast(
              context,
              'Too many attempts. Try again in ${kids.remainingLockout.inSeconds}s.',
            );
          }
          return;
        }
        final pinController = TextEditingController();
        bool? success;
        try {
          success = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Enter Parent PIN'),
              content: TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: '4-digit PIN',
                  counterText: '',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () async {
                    final ok = await kids.verifyPinAndDisable(pinController.text.trim());
                    if (ctx.mounted) Navigator.pop(ctx, ok);
                  },
                  child: const Text('Unlock'),
                ),
              ],
            ),
          );
        } finally {
          pinController.dispose();
        }
        if (success == true) {
          setState(() {});
          if (mounted) showPrismToast(context, 'Kids Mode disabled');
        } else if (success == false) {
          if (mounted) {
            showPrismToast(
              context,
              kids.isLockedOut
                  ? 'Too many attempts. Try again in ${kids.remainingLockout.inSeconds}s.'
                  : 'Incorrect PIN',
            );
          }
        }
      } else {
        await kids.setKidsModeEnabled(false);
        setState(() {});
        if (mounted) showPrismToast(context, 'Kids Mode disabled');
      }
    }
  }

  Future<void> _showKidsPinDialog({VoidCallback? onSuccess}) async {
    final kids = KidsModeService.instance;
    final hasExistingPin = kids.hasPin;
    final currentPinController = TextEditingController();
    final pinController = TextEditingController();
    final confirmController = TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(hasExistingPin ? 'Change Parent PIN' : 'Set 4-Digit Parent PIN'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (hasExistingPin) ...[
                TextField(
                  controller: currentPinController,
                  keyboardType: TextInputType.number,
                  obscureText: true,
                  maxLength: 4,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Current 4-digit PIN',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: PrismSpacing.md),
              ],
              TextField(
                controller: pinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                autofocus: !hasExistingPin,
                decoration: const InputDecoration(
                  labelText: 'New 4-digit PIN',
                  counterText: '',
                ),
              ),
              const SizedBox(height: PrismSpacing.md),
              TextField(
                controller: confirmController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                decoration: const InputDecoration(
                  labelText: 'Confirm 4-digit PIN',
                  counterText: '',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final currentPin = currentPinController.text.trim();
                final pin = pinController.text.trim();
                final confirm = confirmController.text.trim();
                if (hasExistingPin && !_kidsPinRegex.hasMatch(currentPin)) {
                  showPrismToast(ctx, 'Current PIN must be exactly 4 digits');
                  return;
                }
                if (!_kidsPinRegex.hasMatch(pin)) {
                  showPrismToast(ctx, 'PIN must be exactly 4 digits');
                  return;
                }
                if (pin != confirm) {
                  showPrismToast(ctx, 'PINs do not match');
                  return;
                }
                final ok = await kids.setupPinAndEnable(
                  pin,
                  currentPin: hasExistingPin ? currentPin : null,
                );
                if (ok) {
                  if (ctx.mounted) Navigator.pop(ctx);
                  onSuccess?.call();
                  if (mounted) {
                    setState(() {});
                    showPrismToast(context, 'Parent PIN set & Kids Mode active');
                  }
                } else {
                  if (ctx.mounted) {
                    showPrismToast(
                      ctx,
                      kids.isLockedOut
                          ? 'Too many attempts. Try again in ${kids.remainingLockout.inSeconds}s.'
                          : 'Current PIN is incorrect',
                    );
                  }
                }
              },
              child: const Text('Save PIN'),
            ),
          ],
        ),
      );
    } finally {
      currentPinController.dispose();
      pinController.dispose();
      confirmController.dispose();
    }
  }

  Widget _buildKidsSafetySection() {
    final kids = KidsModeService.instance;
    return SettingSectionCard(
      title: 'Kids Mode & Safety',
      subtitle: 'Child-safe listening environment with PIN protection',
      icon: Icons.child_care_rounded,
      children: [
        SettingRow(
          leading: const Icon(Icons.shield_outlined),
          title: 'Kids Mode',
          subtitle: kids.isEnabled
              ? 'Active — explicit tracks blocked & safe catalog only'
              : 'Inactive — full catalog and explicit content accessible',
          trailing: Switch.adaptive(
            value: kids.isEnabled,
            onChanged: (enabled) => _toggleKidsMode(enabled),
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.password_rounded),
          title: kids.hasPin ? 'Change Parent PIN' : 'Set 4-Digit Parent PIN',
          subtitle: kids.hasPin
              ? '4-digit PIN is active'
              : 'Set a PIN to lock Kids Mode against unauthorized exit',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () => _showKidsPinDialog(),
        ),
        SettingRow(
          leading: const Icon(Icons.explicit_outlined),
          title: 'Explicit Content Filter',
          subtitle: 'Exclude tracks marked explicit or containing profanity',
          trailing: Switch.adaptive(
            value: kids.blockExplicitTracks,
            onChanged: kids.isEnabled
                ? (enabled) async {
                    String? enteredPin;
                    if (!enabled && kids.hasPin) {
                      enteredPin = await _promptParentPin(
                        'Enter Parent PIN to disable filter',
                      );
                      if (enteredPin == null) return;
                    }
                    try {
                      await kids.setBlockExplicitTracks(enabled, pin: enteredPin);
                    } on StateError catch (e) {
                      if (mounted) showPrismToast(context, e.message);
                    }
                    if (mounted) setState(() {});
                  }
                : null,
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.subtitles_off_outlined),
          title: 'Clean Lyrics & Titles',
          subtitle: 'Automatically mask explicit words in lyrics and song titles',
          trailing: Switch.adaptive(
            value: kids.maskExplicitLyrics,
            onChanged: kids.isEnabled
                ? (enabled) async {
                    String? enteredPin;
                    if (!enabled && kids.hasPin) {
                      enteredPin = await _promptParentPin(
                        'Enter Parent PIN to disable filter',
                      );
                      if (enteredPin == null) return;
                    }
                    try {
                      await kids.setMaskExplicitLyrics(enabled, pin: enteredPin);
                    } on StateError catch (e) {
                      if (mounted) showPrismToast(context, e.message);
                    }
                    if (mounted) setState(() {});
                  }
                : null,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized && _initError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: Center(
          child: PrismErrorState(
            title: 'Could not load settings',
            message: _initError,
            onRetry: () {
              setState(() {
                _isInitialized = false;
                _initError = null;
                _hasInitialized = true;
              });
              _initialize();
            },
          ),
        ),
      );
    }
    final showAccount = _shouldShowSection('Account & Services', const [
      'account',
      'profile',
      'lastfm',
      'last.fm',
      'scrobble',
      'login',
      'spotify',
    ]);
    final showExperience = _shouldShowSection('App Experience', const [
      'appearance',
      'theme',
      'dark',
      'light',
      'layout',
      'player',
      'accent',
      'motion',
      'region',
      'recommendation',
      'look',
      'preset',
    ]);
    final showAudio = _shouldShowSection('Audio & DSP', const [
      'audio',
      'quality',
      'equalizer',
      'eq',
      'normalization',
      'lufs',
      'volume',
      'fast start',
      'prefetch',
      'crossfade',
      'transition',
      'bedtime',
      'sleep timer',
      'incognito',
      'language',
      'battery',
      'not interested',
    ]);
    final showStorage = _shouldShowSection('Downloads & Storage', const [
      'downloads',
      'storage',
      'wifi',
      'wi-fi',
      'cellular',
      'data saver',
      'artwork',
      'lyrics',
      'quota',
      'cache',
    ]);
    final showKids = _shouldShowSection('Kids & Safety', const [
      'kids',
      'safety',
      'pin',
      'explicit',
      'parent',
      'profanity',
      'child',
    ]);
    final showDevices = _shouldShowSection('Connected Devices', const [
      'connected',
      'devices',
      'wear os',
      'wear',
      'watch',
      'companion',
    ]);
    final showBackup = _shouldShowSection('Backup & Privacy', const [
      'backup',
      'privacy',
      'export',
      'import',
      'restore',
      'crash',
      'logs',
      'sentry',
      'shared backup',
    ]);
    final showAbout = _shouldShowSection('About', const [
      'about',
      'version',
      'update',
      'license',
      'licenses',
      'github',
      'diagnostics',
    ]);
    final anyVisible = showAccount ||
        showExperience ||
        showAudio ||
        showStorage ||
        showKids ||
        showDevices ||
        showBackup ||
        showAbout;

    final theme = Theme.of(context);
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          _buildSliverAppBar(theme),
          SliverToBoxAdapter(
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      PrismSpacing.gutter,
                      PrismSpacing.md,
                      PrismSpacing.gutter,
                      PrismSpacing.xs,
                    ),
                    child: StreamBuilder<UserProfile>(
                      stream: UserProfileService.instance.activeProfileStream,
                      initialData: UserProfileService.instance.getActiveProfile(),
                      builder: (context, snapshot) {
                        final profile = snapshot.data ??
                            UserProfileService.instance.getActiveProfile();
                        return InkWell(
                          borderRadius: BorderRadius.circular(PrismRadius.lg),
                          onTap: () async {
                            await ProfileSwitcherSheet.show(context);
                            _forceRebuild();
                          },
                          child: PrismGlassSurface(
                            borderRadius: BorderRadius.circular(PrismRadius.lg),
                            padding: const EdgeInsets.all(PrismSpacing.md),
                            child: Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor:
                                      Color(profile.avatarColorValue),
                                  child: Text(
                                    profile.avatarEmoji,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                ),
                                const SizedBox(width: PrismSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        profile.name,
                                        style: theme.textTheme.titleMedium,
                                      ),
                                      Text(
                                        _cacheUsageSubtitle ??
                                            'Preferences & storage studio',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: 'Search settings...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchQuery.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear_rounded),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              )
                            : null,
                        filled: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(PrismRadius.lg),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                      ),
                      onChanged: (query) => setState(() => _searchQuery = query.trim().toLowerCase()),
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemCount: _categories.length,
                      itemBuilder: (context, i) {
                        final cat = _categories[i];
                        final isSelected = _selectedCategory == cat;
                        return ChoiceChip(
                          label: Text(cat),
                          selected: isSelected,
                          onSelected: (_) {
                            PrismHaptics.selection();
                            setState(() => _selectedCategory = cat);
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!anyVisible)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: PrismSpacing.gutter,
                        vertical: PrismSpacing.xxl,
                      ),
                      child: PrismEmptyState(
                        icon: Icons.search_off_rounded,
                        message: 'No settings match "$_searchQuery"',
                        actionLabel: 'Clear search',
                        onAction: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                    ),
                  if (showAccount) ...[
                    _buildAccountSection(),
                    const SizedBox(height: 16),
                  ],
                  if (showExperience) ...[
                    _buildAppExperienceSection(),
                    const SizedBox(height: 16),
                  ],
                  if (showAudio) ...[
                    _buildAudioPlaybackSection(),
                    const SizedBox(height: 16),
                  ],
                  if (showStorage) ...[
                    _buildDataStorageSection(),
                    const SizedBox(height: 16),
                  ],
                  if (showKids) ...[
                    _buildKidsSafetySection(),
                    const SizedBox(height: 16),
                  ],
                  if (showDevices) ...[
                    _buildConnectedDevicesSection(),
                    const SizedBox(height: 16),
                  ],
                  if (showBackup) ...[
                    _buildBackupPrivacySection(),
                    const SizedBox(height: 16),
                  ],
                  if (showAbout) ...[
                    _buildAboutSection(),
                    const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const PrismPersistentMiniPlayer(),
    );
  }

  Widget _buildSliverAppBar(ThemeData theme) {
    final connected = _lastFmService.isAuthenticated;
    final recoMode = _recommendationService?.mode;
    final isDark = theme.brightness == Brightness.dark;
    final titleColor = isDark ? PrismColors.onScrim : theme.colorScheme.onSurface;
    final subtitleColor = isDark
        ? PrismColors.onScrim.withValues(alpha: 0.85)
        : theme.colorScheme.onSurfaceVariant;

    return SliverAppBar(
      expandedHeight: 205.0,
      floating: false,
      pinned: true,
      backgroundColor: theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        background: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: isDark
                  ? [
                      theme.colorScheme.primary.withValues(alpha: 0.55),
                      theme.colorScheme.primary.withValues(alpha: 0.12),
                      theme.colorScheme.surface,
                    ]
                  : [
                      theme.colorScheme.primary.withValues(alpha: 0.16),
                      theme.colorScheme.primary.withValues(alpha: 0.05),
                      theme.colorScheme.surface,
                    ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 56, 24, 16),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: SingleChildScrollView(
                physics: const NeverScrollableScrollPhysics(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Settings',
                      style: theme.textTheme.headlineLarge?.copyWith(
                        color: titleColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tune Prism to match your mood.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: subtitleColor,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (_lastFmService.hasValidCredentials)
                          _PillBadge(
                            icon: connected
                                ? Icons.check_circle_rounded
                                : Icons.cloud_off_rounded,
                            text: connected ? 'Last.fm linked' : 'Last.fm offline',
                          ),
                        if (recoMode != null)
                          _PillBadge(
                            icon: Icons.auto_awesome_rounded,
                            text: 'Mode: ${recoMode.name}',
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAccountSection() {
    return SettingSectionCard(
      title: 'Account & Services',
      subtitle: 'Manage your connected integrations',
      icon: Icons.person_outline_rounded,
      children: [
        if (!_isInitialized)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 12),
                Expanded(child: Text('Initializing...')),
              ],
            ),
          ),
        if (_isInitialized) ...[
          SettingRow(
            leading: CircleAvatar(
              radius: 14,
              backgroundColor: Color(UserProfileService.instance.getActiveProfile().avatarColorValue),
              child: Text(
                UserProfileService.instance.getActiveProfile().avatarEmoji,
                style: const TextStyle(fontSize: 14),
              ),
            ),
            title: 'Active Profile',
            subtitle: '${UserProfileService.instance.getActiveProfile().name}${UserProfileService.instance.getActiveProfile().isKidsMode ? ' · Kids Mode' : ''}',
            trailing: OutlinedButton(
              onPressed: () async {
                await ProfileSwitcherSheet.show(context);
                _forceRebuild();
              },
              child: const Text('Switch'),
            ),
          ),
          if (_lastFmService.hasValidCredentials) ...[
            if (_lastFmService.isAuthenticated) ...[
              SettingRow(
                leading: const Icon(Icons.check_circle_outline_rounded),
                title: 'Connected',
                subtitle: _lastFmService.username ?? 'Last.fm',
                trailing: TextButton(
                  onPressed: () async {
                    await _lastFmService.logout();
                    _forceRebuild();
                    if (mounted) {
                      showPrismToast(context, 'Logged out from Last.fm');
                    }
                  },
                  child: const Text('Logout'),
                ),
              ),
              SettingRow(
                leading: const Icon(Icons.history_rounded),
                title: 'Scrobbling',
                subtitle: 'Automatically track your listening history',
                trailing: Icon(
                  Icons.check_circle_rounded,
                  color: context.prismSpec.success,
                  size: PrismIconSize.md,
                ),
              ),
            ],
            if (!_lastFmService.isAuthenticated)
              SettingRow(
                leading: const Icon(Icons.music_note_rounded),
                title: 'Connect to Last.fm',
                subtitle:
                    'Track your listening history and get recommendations',
                trailing: FilledButton.tonal(
                  onPressed: () => SettingsDialogs.showLoginDialog(
                    context,
                    _lastFmService,
                    _forceRebuild,
                  ),
                  child: const Text('Login'),
                ),
              ),
            SettingRow(
              leading: const Icon(Icons.key_rounded),
              title: 'Last.fm API Credentials',
              subtitle: _lastFmService.hasCustomCredentials
                  ? 'Custom API credentials configured'
                  : 'Default build-time credentials active',
              trailing: TextButton(
                onPressed: () => SettingsDialogs.showLastFmCredentialsDialog(
                  context,
                  _lastFmService,
                  _forceRebuild,
                ),
                child: const Text('Configure'),
              ),
            ),
          ] else ...[
            SettingRow(
              leading: const Icon(Icons.key_off_rounded),
              title: 'Last.fm Scrobbling',
              subtitle:
                  'API credentials required to enable Last.fm login & scrobbling',
              trailing: FilledButton.tonal(
                onPressed: () => SettingsDialogs.showLastFmCredentialsDialog(
                  context,
                  _lastFmService,
                  _forceRebuild,
                ),
                child: const Text('Configure'),
              ),
            ),
          ],
        ],
        SettingRow(
          leading: const Icon(Icons.graphic_eq_rounded),
          title: 'Spotify Integration',
          subtitle: _settingsService.spotifyClientId != null
              ? 'Configured • Uncapped Web API & ISRC'
              : 'Optional • Embed fallback active (capped at 100)',
          trailing: FilledButton.tonal(
            onPressed: () => SettingsDialogs.showSpotifyCredentialsDialog(
              context,
              _forceRebuild,
            ),
            child: Text(
              _settingsService.spotifyClientId != null ? 'Edit' : 'Configure',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAppExperienceSection() {
    return SettingSectionCard(
      title: 'App Experience',
      subtitle: 'Customize the look, feel, and recommendations',
      icon: Icons.palette_outlined,
      children: [
        BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            return SettingRow(
              leading: Icon(
                state.themeMode == ThemeMode.dark
                    ? Icons.dark_mode_outlined
                    : state.themeMode == ThemeMode.light
                        ? Icons.light_mode_outlined
                        : Icons.brightness_auto_outlined,
              ),
              title: 'Theme Mode',
              subtitle: state.themeMode == ThemeMode.dark
                  ? 'Dark'
                  : state.themeMode == ThemeMode.light
                      ? 'Light'
                      : 'System Default',
              onTap: () => SettingsDialogs.showThemeModeDialog(context),
            );
          },
        ),
        BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, themeState) {
            return SettingRow(
              leading: const Icon(Icons.colorize_rounded),
              title: 'Accent from artwork',
              subtitle: themeState.isDynamicColorEnabled
                  ? 'App accent follows the playing song'
                  : 'Using the fixed Prism accent',
              trailing: Switch.adaptive(
                value: themeState.isDynamicColorEnabled,
                onChanged: (_) => context
                    .read<ThemeBloc>()
                    .add(const ToggleDynamicColorEvent()),
              ),
            );
          },
        ),
        BlocBuilder<ThemeBloc, ThemeState>(
          builder: (context, state) {
            return SettingRow(
              leading: Icon(
                state.layoutMode == LayoutMode.grid
                    ? Icons.grid_view_rounded
                    : state.layoutMode == LayoutMode.minimalist
                        ? Icons.view_headline_rounded
                        : Icons.view_list_rounded,
              ),
              title: 'Layout Mode',
              subtitle: state.layoutMode == LayoutMode.grid
                  ? 'Grid'
                  : state.layoutMode == LayoutMode.minimalist
                      ? 'Minimalist'
                      : 'List',
              onTap: () => SettingsDialogs.showLayoutModeDialog(context),
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.dashboard_customize_outlined),
          title: 'Player Layout',
          subtitle: _settingsService.playerUiStyle.label,
          onTap: () => SettingsDialogs.showPlayerUiStyleDialog(
            context,
            _forceRebuild,
          ),
        ),
        if (_isInitialized)
          SettingRow(
            leading: Text(
              _settingsService.selectedCountry.flag,
              style: const TextStyle(fontSize: 24),
            ),
            title: 'Trending Region',
            subtitle: _settingsService.selectedCountry.name,
            trailing: const Icon(Icons.chevron_right_rounded, size: 20),
            onTap: () =>
                showCountrySelectionSheet(context, _settingsService, _forceRebuild),
          ),
        if (_isInitialized && _recommendationService != null)
          SettingRow(
            leading: const Icon(Icons.auto_awesome_outlined),
            title: 'Recommendation Mode',
            subtitle: _recommendationService!.mode == RecommendationMode.similar
                ? 'Similar artists & genres'
                : 'Discover new music',
            trailing: TextButton(
              onPressed: () async {
                final newMode =
                    _recommendationService!.mode == RecommendationMode.similar
                        ? RecommendationMode.discover
                        : RecommendationMode.similar;
                await _recommendationService!.setMode(newMode);
                _forceRebuild();
              },
              child: const Text('Toggle'),
            ),
          ),
        SettingRow(
          leading: const Icon(Icons.motion_photos_off_rounded),
          title: 'Reduced Motion',
          subtitle: _settingsService.reducedMotionMode
              ? 'Animations disabled for accessibility and smoothness'
              : 'Standard motion and transitions active',
          trailing: Switch.adaptive(
            value: _settingsService.reducedMotionMode,
            onChanged: (val) async {
              await _settingsService.setReducedMotionMode(val);
              if (mounted) setState(() {});
            },
          ),
        ),
      ],
    );
  }

  Widget _buildAudioPlaybackSection() {
    return SettingSectionCard(
      title: 'Audio & Playback',
      subtitle: 'Quality, equalizer, and behavior',
      icon: Icons.graphic_eq_rounded,
      children: [
        BlocBuilder<PlayerBloc, PlayerState>(
          buildWhen: (prev, curr) => prev.audioQuality != curr.audioQuality,
          builder: (context, state) {
            final quality = state.audioQuality;
            // Keep these in sync with the AudioQuality entity bitrates —
            // the labels previously advertised 96/192 kbps.
            final subtitle = quality.displayName;
            return SettingRow(
              leading: const Icon(Icons.waves_rounded),
              title: 'Audio Quality',
              subtitle: subtitle,
              onTap: () => SettingsDialogs.showAudioQualityDialog(context),
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.tune_rounded),
          title: 'Equalizer',
          subtitle: 'Customize audio output',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () {
            showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (context) => EqualizerBottomSheet(
                equalizerService: getIt<AudioPlayerService>().equalizer,
              ),
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.volume_up_rounded),
          title: 'Audio Normalization',
          subtitle: 'Consistent volume (${_settingsService.audioNormalizationTarget})',
          trailing: Switch.adaptive(
            value: _settingsService.audioNormalizationEnabled,
            onChanged: (value) async {
              await _settingsService.setAudioNormalizationEnabled(value);
              setState(() {});
            },
          ),
          onTap: () => SettingsDialogs.showNormalizationDialog(context, () => setState(() {})),
        ),
        SettingRow(
          leading: const Icon(Icons.bolt_rounded),
          title: 'Fast Start',
          subtitle: 'Start streams at medium quality for quicker playback',
          trailing: Switch.adaptive(
            value: _fastStartEnabled,
            onChanged: (value) async {
              await _settingsService.setFastStartEnabled(value);
              setState(() => _fastStartEnabled = value);
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.nightlight_round),
          title: 'Bedtime Mode (Sleep Timer)',
          subtitle: _settingsService.sleepTimerBedtimeMode
              ? 'Gradually fades volume to zero as sleep timer expires'
              : 'Stops audio abruptly when sleep timer ends',
          trailing: Switch.adaptive(
            value: _settingsService.sleepTimerBedtimeMode,
            onChanged: (val) async {
              await _settingsService.setSleepTimerBedtimeMode(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.cloud_download_outlined),
          title: 'Prefetch Lookahead',
          subtitle: 'Prefetch the next $_prefetchLookahead track(s)',
          trailing: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: 0, label: Text('0')),
              ButtonSegment(value: 1, label: Text('1')),
              ButtonSegment(value: 2, label: Text('2')),
              ButtonSegment(value: 3, label: Text('3')),
            ],
            // The service default is 3 — the old 0–2 control rendered with
            // nothing selected on a fresh install.
            selected: {_prefetchLookahead.clamp(0, 3)},
            onSelectionChanged: (selection) async {
              final value = selection.first;
              await _settingsService.setPrefetchLookahead(value);
              setState(() => _prefetchLookahead = value);
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.shuffle_rounded),
          title: 'Auto Shuffle',
          subtitle: 'Shuffle queue automatically',
          trailing: Switch.adaptive(
            value: _settingsService.autoShuffle,
            onChanged: (value) async {
              await _settingsService.setAutoShuffle(value);
              setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.autorenew_rounded),
          title: 'Auto-Play',
          subtitle: 'Keep playing similar songs when queue ends',
          trailing: Switch.adaptive(
            value: _settingsService.autoPlay,
            onChanged: (value) async {
              await _settingsService.setAutoPlay(value);
              setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.history_toggle_off_rounded),
          title: 'Restore Queue on Launch',
          subtitle: 'Restore previous queue safely paused without surprise playback',
          trailing: Switch.adaptive(
            value: _settingsService.restoreQueueOnLaunch,
            onChanged: (value) async {
              await _settingsService.setRestoreQueueOnLaunch(value);
              setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.privacy_tip_outlined),
          title: 'Exclude Incognito Sessions',
          subtitle: 'Do not persist private listening sessions to disk',
          trailing: Switch.adaptive(
            value: _settingsService.excludeIncognitoQueue,
            onChanged: (value) async {
              await _settingsService.setExcludeIncognitoQueue(value);
              setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.delete_sweep_outlined),
          title: 'Clear Saved Queue',
          subtitle: 'Erase persisted listening queue from private storage',
          trailing: TextButton(
            onPressed: () async {
              await QueuePersistenceService.instance.clearSession();
              if (!mounted) return;
              context.read<PlayerBloc>().add(const ClearPersistedQueueEvent());
              showPrismToast(context, 'Saved queue session cleared');
            },
            child: const Text('Clear'),
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.translate_rounded),
          title: 'App Language',
          subtitle: supportedPrismLanguages
              .firstWhere(
                (l) => l.code == _settingsService.appLanguage,
                orElse: () => supportedPrismLanguages.first,
              )
              .nativeName,
          onTap: _showAppLanguageDialog,
        ),
        SettingRow(
          leading: const Icon(Icons.language_rounded),
          title: 'Music Languages',
          subtitle: _settingsService.preferredLanguages.join(', '),
          onTap: () async {
            await SettingsDialogs.showLanguagePreferencesDialog(context, _forceRebuild);
          },
        ),
        SettingRow(
          leading: const Icon(Icons.thumb_down_outlined),
          title: 'Not Interested Feedback',
          subtitle: '${_settingsService.notInterestedSongs.length} songs, ${_settingsService.notInterestedArtists.length} artists hidden',
          onTap: () async {
            await SettingsDialogs.showNotInterestedDialog(context, _forceRebuild);
          },
        ),
        SettingRow(
          leading: const Icon(Icons.tune_rounded),
          title: 'Track Transition (Fade Out / In)',
          subtitle: _settingsService.crossfadeDuration <= 0
              ? 'Off — seamless cut between songs'
              : 'Currently ${_settingsService.crossfadeDuration.toStringAsFixed(1)}s (fade out & in)',
          onTap: () async {
            await SettingsDialogs.showTrackTransitionDialog(context);
            _forceRebuild();
          },
        ),
        if (!kIsWeb && Platform.isAndroid)
          SettingRow(
            leading: const Icon(Icons.battery_charging_full_rounded),
            title: 'Unrestricted Battery Usage',
            subtitle:
                'Prevents Android from stopping audio playback in the background',
            trailing: _isBatteryOptimizationIgnored == true
                ? Icon(
                    Icons.check_circle_rounded,
                    color: context.prismSpec.success,
                    size: PrismIconSize.md,
                  )
                : TextButton(
                    onPressed: () async {
                      await PermissionService.requestIgnoreBatteryOptimizations();
                      final ignored = await PermissionService
                          .hasIgnoreBatteryOptimizations();
                      if (mounted) {
                        setState(() => _isBatteryOptimizationIgnored = ignored);
                      }
                    },
                    child: const Text('Optimize'),
                  ),
          ),
      ],
    );
  }

  Widget _buildConnectedDevicesSection() {
    return SettingSectionCard(
      title: 'Connected Devices',
      subtitle: 'Smartwatch controls and companion integration',
      icon: Icons.watch_rounded,
      children: [
        SettingRow(
          leading: const Icon(Icons.watch_rounded),
          title: 'Wear OS Companion',
          subtitle: 'Sync playback controls and track metadata to smartwatch',
          trailing: Switch.adaptive(
            value: _settingsService.isWearOsCompanionEnabled,
            onChanged: (val) async {
              await _settingsService.setWearOsCompanionEnabled(val);
              setState(() {});
            },
          ),
        ),
      ],
    );
  }

  Widget _buildDataStorageSection() {
    return SettingSectionCard(
      title: 'Data & Storage',
      subtitle: 'Downloads and cache management',
      icon: Icons.storage_outlined,
      children: [
        SettingRow(
          leading: const Icon(Icons.wifi_rounded),
          title: 'Download over Wi-Fi only',
          subtitle: _settingsService.downloadWifiOnly
              ? 'Only download audio tracks when connected to Wi-Fi'
              : 'Allow downloads over cellular/mobile data networks',
          trailing: Switch.adaptive(
            value: _settingsService.downloadWifiOnly,
            onChanged: (val) async {
              await _settingsService.setDownloadWifiOnly(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.data_saver_on_rounded),
          title: 'Cellular Data Saver',
          subtitle: _settingsService.cellularDataSaver
              ? 'Data saver active: conservative bitrates on mobile networks'
              : 'Prefer high quality playback regardless of network type',
          trailing: Switch.adaptive(
            value: _settingsService.cellularDataSaver,
            onChanged: (val) async {
              await _settingsService.setCellularDataSaver(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.image_outlined),
          title: 'Save Offline Artwork',
          subtitle: _settingsService.offlineArtworkPersistence
              ? 'Cache high-resolution artwork for offline playback'
              : 'Save audio file only without local artwork caching',
          trailing: Switch.adaptive(
            value: _settingsService.offlineArtworkPersistence,
            onChanged: (val) async {
              await _settingsService.setOfflineArtworkPersistence(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.lyrics_outlined),
          title: 'Save Synced Lyrics',
          subtitle: _settingsService.offlineLyricsPersistence
              ? 'Save word-by-word synchronized lyrics alongside audio downloads'
              : 'Download audio file only without local lyrics',
          trailing: Switch.adaptive(
            value: _settingsService.offlineLyricsPersistence,
            onChanged: (val) async {
              await _settingsService.setOfflineLyricsPersistence(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.high_quality_rounded),
          title: 'Download Audio Quality',
          subtitle: AudioQuality.fromString(_settingsService.downloadAudioQuality).displayName,
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () => SettingsDialogs.showDownloadQualityDialog(
            context,
            onChanged: () {
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.folder_outlined),
          title: 'Download Folder',
          subtitle: _settingsService.downloadFolderPath ?? 'Default',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () => SettingsDialogs.showDownloadFolderDialog(
            context,
            _settingsService,
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.favorite_outline_rounded),
          title: 'Auto-Download Liked Songs',
          subtitle: _settingsService.autoDownloadLikedSongs
              ? 'Automatically download songs when you like them'
              : 'Do not automatically download liked songs',
          trailing: Switch.adaptive(
            value: _settingsService.autoDownloadLikedSongs,
            onChanged: (val) async {
              await _settingsService.setAutoDownloadLikedSongs(val);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.pie_chart_outline_rounded),
          title: 'Download Storage Quota',
          subtitle: _settingsService.downloadStorageQuotaMB == 0
              ? 'Unlimited'
              : '${_settingsService.downloadStorageQuotaMB >= 1024 ? (_settingsService.downloadStorageQuotaMB / 1024).toStringAsFixed(0) : _settingsService.downloadStorageQuotaMB} ${_settingsService.downloadStorageQuotaMB >= 1024 ? 'GB' : 'MB'} max',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () => _showStorageQuotaDialog(context),
        ),
        SettingRow(
          leading: const Icon(Icons.download_rounded),
          title: 'Downloads',
          subtitle: 'Manage downloaded songs',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (context) => const DownloadsPage()),
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.cleaning_services_outlined),
          title: 'Cache',
          subtitle: _cacheUsageSubtitle ?? 'Clear temporary files',
          onTap: () => SettingsDialogs.showClearCacheDialog(
            context,
            onCleared: _refreshStorageInfo,
          ),
        ),
      ],
    );
  }

  Widget _buildBackupPrivacySection() {
    return SettingSectionCard(
      title: 'Backup & Privacy',
      subtitle: 'Where your library backup lives',
      icon: Icons.backup_outlined,
      children: [
        SettingRow(
          leading: const Icon(Icons.backup_outlined),
          title: 'Automatic backup',
          subtitle: _autoBackupEnabled
              ? 'Saves your library, history and searches after changes '
                  '(app-private storage)'
              : 'Automatic backups are off',
          trailing: Switch.adaptive(
            value: _autoBackupEnabled,
            onChanged: (value) async {
              await _settingsService.setAutoBackupEnabled(value);
              if (mounted) setState(() => _autoBackupEnabled = value);
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.folder_shared_outlined),
          title: 'Keep a copy in shared storage',
          subtitle: _sharedBackupEnabled
              ? 'Extra copy in Downloads survives an uninstall — but other '
                  'apps with storage access can read it'
              : 'Off — backups stay private to the app',
          trailing: Switch.adaptive(
            value: _sharedBackupEnabled,
            onChanged: (value) async {
              await _settingsService.setSharedBackupEnabled(value);
              if (mounted) setState(() => _sharedBackupEnabled = value);
              if (value) await LocalBackupService.instance.backup();
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.info_outline_rounded),
          title: 'Backup Status',
          subtitle: _latestBackupInfo != null
              ? '${_latestBackupInfo!.totalItems} items · ${Formatters.formatBytes(_latestBackupInfo!.fileSizeBytes)}\nLast backup: ${_formatBackupDate(_latestBackupInfo!.timestamp)}'
              : 'No backup snapshot found on this device',
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _autoBackupEnabled
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _autoBackupEnabled ? 'Active' : 'Disabled',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: _autoBackupEnabled
                        ? Theme.of(context).colorScheme.onPrimaryContainer
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.cloud_sync_outlined),
          title: 'Back up now',
          subtitle: 'Write local backup snapshot immediately',
          onTap: () async {
            final result = await LocalBackupService.instance.backup();
            if (!mounted) return;
            if (result.isSuccess) {
              showPrismToast(
                context,
                'Backup saved: ${result.totalItems} items (${Formatters.formatBytes(result.bytesWritten)})',
              );
            } else {
              showPrismToast(
                context,
                'Backup failed: ${result.error ?? 'unknown error'}',
              );
            }
            await _refreshBackupInfo();
          },
        ),
        SettingRow(
          leading: const Icon(Icons.file_upload_outlined),
          title: 'Export backup',
          subtitle: 'Share or export backup JSON archive',
          onTap: _exportBackup,
        ),
        SettingRow(
          leading: const Icon(Icons.settings_backup_restore_rounded),
          title: 'Portable Backup & Restore',
          subtitle: 'Export, inspect, merge or restore library backups',
          onTap: () => showPortableBackupSheet(context, onBackupChanged: _refreshBackupInfo),
        ),
        SettingRow(
          leading: const Icon(Icons.tune_rounded),
          title: 'Export app settings',
          subtitle: 'Backup app preferences and configurations to JSON',
          onTap: _exportSettings,
        ),
        SettingRow(
          leading: const Icon(Icons.settings_suggest_rounded),
          title: 'Import app settings',
          subtitle: 'Restore settings and preferences from JSON',
          onTap: _importSettings,
        ),
        SettingRow(
          leading: const Icon(Icons.bug_report_outlined),
          title: 'Anonymous Crash Reporting',
          subtitle: _settingsService.crashReportingEnabled
              ? 'Sends anonymized, PII-scrubbed crash diagnostics'
              : 'Disabled — crash diagnostics are kept on-device only',
          trailing: Switch.adaptive(
            value: _settingsService.crashReportingEnabled,
            onChanged: (value) async {
              await _settingsService.setCrashReportingEnabled(value);
              if (mounted) setState(() {});
            },
          ),
        ),
        SettingRow(
          leading: const Icon(Icons.article_outlined),
          title: 'Diagnostic & Crash Logs',
          subtitle: 'View, copy or clear local crash reports ($_crashReportCount logged)',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () => _showCrashLogsSheet(context),
        ),
        SettingRow(
          leading: Icon(
            Icons.delete_outline_rounded,
            color: Theme.of(context).colorScheme.error,
          ),
          title: 'Delete backup files',
          subtitle: 'Remove all local backup snapshot files',
          onTap: _confirmAndDeleteBackup,
        ),
      ],
    );
  }

  Widget _buildAboutSection() {
    return SettingSectionCard(
      title: 'About',
      subtitle: 'Build details, diagnostics, source code & licenses',
      icon: Icons.info_outline_rounded,
      children: [
        SettingRow(
          leading: const PrismLogoMark(size: 24),
          title: 'Version',
          subtitle: 'Prism Music $_appVersion',
          trailing: const Icon(Icons.copy_rounded, size: 16),
          onTap: () {
            unawaited(
              Clipboard.setData(ClipboardData(text: 'Prism Music $_appVersion')),
            );
            showPrismToast(context, 'Version copied to clipboard');
          },
        ),
        SettingRow(
          leading: const Icon(Icons.system_update_rounded),
          title: 'Check for Updates',
          subtitle: _isCheckingUpdate
              ? 'Checking GitHub for updates...'
              : 'Check if a newer version is available',
          trailing: _isCheckingUpdate
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh_rounded, size: 20),
          onTap: _isCheckingUpdate ? null : _manualCheckForUpdate,
        ),
        SettingRow(
          leading: const Icon(Icons.code_rounded),
          title: 'Source Code',
          subtitle: 'GitHub repository (Jeswanth-009/Prism-Music)',
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => _openUrl('https://github.com/Jeswanth-009/Prism-Music'),
        ),
        SettingRow(
          leading: const Icon(Icons.bug_report_outlined),
          title: 'Support & Issues',
          subtitle: 'Report a bug or suggest improvements',
          trailing: const Icon(Icons.open_in_new_rounded, size: 18),
          onTap: () => _openUrl('https://github.com/Jeswanth-009/Prism-Music/issues'),
        ),
        SettingRow(
          leading: const Icon(Icons.description_outlined),
          title: 'Open Source Licenses',
          subtitle: 'Third-party libraries & license texts',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () {
            showLicensePage(
              context: context,
              applicationName: 'Prism Music',
              applicationVersion: _appVersion,
              applicationIcon: const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: PrismLogoMark(size: 54),
              ),
              applicationLegalese: 'Crafted with precision for private, offline-first music listening.',
            );
          },
        ),
        SettingRow(
          leading: const Icon(Icons.terminal_rounded),
          title: 'Diagnostics & System Info',
          subtitle: 'Platform, audio engine, cache & backup details',
          trailing: const Icon(Icons.chevron_right_rounded, size: 20),
          onTap: () => showPrismDiagnosticsSheet(context),
        ),
      ],
    );
  }

  Future<void> _manualCheckForUpdate() async {
    setState(() => _isCheckingUpdate = true);
    try {
      final info = await AppUpdateService.instance.checkForUpdate(force: true);
      if (!mounted) return;

      if (info == null) {
        showPrismToast(
          context,
          AppUpdateService.instance.lastCheckError ??
              'Unable to check for updates. Please check your internet connection.',
        );
      } else if (info.hasUpdate) {
        await PrismUpdateDialog.show(context, info);
      } else {
        final buildSuffix =
            info.currentBuildNumber > 0 ? '+${info.currentBuildNumber}' : '';
        showPrismToast(
          context,
          'You are on the latest version (v${info.currentVersion}$buildSuffix)',
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingUpdate = false);
    }
  }

  Future<void> _openUrl(String urlString) async {
    final url = Uri.parse(urlString);
    try {
      final launched = await launchUrl(
        url,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && mounted) {
        showPrismToast(context, 'Could not open the browser');
      }
    } catch (_) {
      if (mounted) showPrismToast(context, 'Could not open the browser');
    }
  }
}

class _PillBadge extends StatelessWidget {
  const _PillBadge({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark
            ? PrismColors.scrim.withValues(alpha: 0.22)
            : theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? PrismColors.onScrim.withValues(alpha: 0.25)
              : theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: PrismIconSize.xs,
            color: isDark ? PrismColors.onScrim : theme.colorScheme.primary,
          ),
          const SizedBox(width: PrismSpacing.xs + 2),
          Text(
            text,
            style: theme.textTheme.labelMedium?.copyWith(
              color: isDark ? PrismColors.onScrim : theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
