import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../providers/billing_provider.dart';
import '../../providers/customer_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/mobile_provider.dart';
import '../../providers/printer_provider.dart';
import '../../providers/settings_provider.dart';
import '../../services/backup/backup_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/date_utils.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/confirmation_dialog.dart';
import '../../widgets/common/empty_state.dart';

/// Backup and restore.
///
/// The application is entirely offline, so a backup is the only thing
/// standing between a failed disk and the loss of the shop's whole
/// history. This screen therefore leads with that fact rather than
/// burying it.
///
/// Two safety rules are visible in the flow:
///
///  * A backup **never overwrites** an existing file — filenames carry a
///    timestamp, and a collision gets a numeric suffix.
///  * A restore **always confirms first**, showing what is inside the
///    chosen file, and writes a safety copy of the current data before
///    replacing anything.
class BackupRestoreScreen extends StatefulWidget {
  const BackupRestoreScreen({super.key});

  @override
  State<BackupRestoreScreen> createState() => _BackupRestoreScreenState();
}

class _BackupRestoreScreenState extends State<BackupRestoreScreen> {
  final BackupService _backup = BackupService();

  bool _isBackingUp = false;
  bool _isRestoring = false;
  String? _defaultDirectory;
  List<FileSystemEntity> _existingBackups = const [];
  BackupResult? _lastResult;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDefaults());
  }

  Future<void> _loadDefaults() async {
    try {
      final documents = await getApplicationDocumentsDirectory();
      final directory =
          await _backup.defaultBackupDirectory(documents.path);
      final existing = await _backup.listBackups(directory);

      if (!mounted) return;
      setState(() {
        _defaultDirectory = directory;
        _existingBackups = existing;
      });
    } catch (_) {
      // A missing Documents folder is not fatal — the user can still
      // pick any folder manually.
    }
  }

  // ─── Backup ─────────────────────────────────────────────────

  Future<void> _backupToDefault() async {
    final directory = _defaultDirectory;
    if (directory == null) {
      await _backupToChosenFolder();
      return;
    }
    await _runBackup(directory);
  }

  Future<void> _backupToChosenFolder() async {
    final directory = await getDirectoryPath(
      confirmButtonText: 'Save backup here',
      initialDirectory: _defaultDirectory,
    );
    if (directory == null) return;
    await _runBackup(directory);
  }

  Future<void> _runBackup(String directory) async {
    setState(() {
      _isBackingUp = true;
      _lastResult = null;
    });

    try {
      final result = await _backup.backupTo(directory);
      if (!mounted) return;
      setState(() => _lastResult = result);
      AppSnack.success(context, 'Backup saved successfully.');
      await _loadDefaults();
    } on BackupException catch (e) {
      if (mounted) AppSnack.error(context, e.message);
    } catch (_) {
      if (mounted) {
        AppSnack.error(
          context,
          'Unable to create the backup. Please try a different folder.',
        );
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  // ─── Restore ────────────────────────────────────────────────

  Future<void> _pickAndRestore() async {
    final file = await openFile(
      confirmButtonText: 'Open backup',
      initialDirectory: _defaultDirectory,
      acceptedTypeGroups: [
        const XTypeGroup(
          label: 'Mobile Shop backup',
          extensions: [BackupService.fileExtension],
        ),
      ],
    );
    if (file == null) return;
    await _restoreFrom(file.path);
  }

  Future<void> _restoreFrom(String path) async {
    // Inspect first: nothing on disk is touched until the user has seen
    // what is in the file and agreed.
    late final BackupManifest manifest;
    try {
      manifest = await _backup.inspect(path);
    } on BackupException catch (e) {
      if (mounted) AppSnack.error(context, e.message);
      return;
    }

    if (!mounted) return;

    final confirmed = await ConfirmationDialog.show(
      context,
      title: 'Restore this backup?',
      message: 'This will replace all the stock, bills and customers '
          'currently on this computer with the contents of the backup '
          'file. A safety copy of your current data will be saved first.',
      detail: 'File: ${manifest.fileName}\n'
          'Created: ${AppDateUtils.formatDateTime(manifest.createdAt)}\n'
          'Contains: ${manifest.mobileCount} mobiles, '
          '${manifest.billCount} bills, '
          '${manifest.customerCount} customers',
      confirmLabel: 'Restore',
      isDestructive: true,
      icon: Icons.settings_backup_restore,
      requireTypedConfirmation: 'RESTORE',
    );
    if (!confirmed || !mounted) return;

    setState(() {
      _isRestoring = true;
      _lastResult = null;
    });

    try {
      final result = await _backup.restoreFrom(
        path,
        confirmed: true,
        replaceExisting: true,
        safetyCopyDirectory: _defaultDirectory,
      );

      if (!mounted) return;
      setState(() => _lastResult = result);

      // Everything in memory is now stale; reload every provider.
      await _reloadEverything();
      if (!mounted) return;

      AppSnack.success(context, 'Restore completed.');
    } on BackupException catch (e) {
      if (mounted) AppSnack.error(context, e.message);
    } catch (_) {
      if (mounted) {
        AppSnack.error(
          context,
          'The restore could not be completed. Your existing data has '
          'not been changed.',
        );
      }
    } finally {
      if (mounted) setState(() => _isRestoring = false);
    }
  }

  Future<void> _reloadEverything() async {
    if (!mounted) return;
    await context.read<SettingsProvider>().reload();
    if (!mounted) return;
    await context.read<PrinterProvider>().reload();
    if (!mounted) return;
    await context.read<MobileProvider>().load();
    if (!mounted) return;
    await context.read<BillingProvider>().loadBills();
    if (!mounted) return;
    await context.read<CustomerProvider>().load();
    if (!mounted) return;
    await context.read<DashboardProvider>().refresh();
  }

  // ─── Build ──────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isBusy = _isBackingUp || _isRestoring;

    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              _whyItMatters(),
              const SizedBox(height: 16),
              _backupCard(isBusy),
              const SizedBox(height: 16),
              _restoreCard(isBusy),
              if (_existingBackups.isNotEmpty) ...[
                const SizedBox(height: 16),
                _existingBackupsCard(isBusy),
              ],
              if (_lastResult != null) ...[
                const SizedBox(height: 16),
                _resultCard(_lastResult!),
              ],
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _whyItMatters() => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppColors.info.withValues(alpha: .07),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.info.withValues(alpha: .22)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 21,
              color: AppColors.info,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Your data lives only on this computer',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Nothing is stored in the cloud, which keeps the '
                    'application fully offline — but it also means a '
                    'failed hard disk would take your entire stock and '
                    'sales history with it. Take a backup regularly and '
                    'keep a copy somewhere else, such as a USB drive.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.55,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: .7),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  Widget _backupCard(bool isBusy) => SectionCard(
        title: 'Backup Data',
        subtitle: 'Saves stock, bills, customers, settings and the admin '
            'password to a single file',
        icon: Icons.backup_outlined,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_defaultDirectory != null) ...[
              InfoRow(
                label: 'Default folder',
                value: _defaultDirectory!,
                icon: Icons.folder_outlined,
                labelWidth: 120,
              ),
              const SizedBox(height: 14),
            ],
            Row(
              children: [
                AppButton(
                  text: 'Backup Now',
                  icon: Icons.save_outlined,
                  isLoading: _isBackingUp,
                  onPressed: isBusy ? null : _backupToDefault,
                ),
                const SizedBox(width: 12),
                AppButton.secondary(
                  text: 'Choose Folder…',
                  icon: Icons.folder_open_outlined,
                  onPressed: isBusy ? null : _backupToChosenFolder,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Backups are never overwritten — each one is saved with the '
              'date and time in its filename.',
              style: TextStyle(
                fontSize: 11.5,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: .5),
              ),
            ),
          ],
        ),
      );

  Widget _restoreCard(bool isBusy) => SectionCard(
        title: 'Restore Data',
        subtitle: 'Replaces everything on this computer with a backup',
        icon: Icons.settings_backup_restore,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: .08),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: .28),
                ),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Restoring replaces your current stock, bills and '
                      'customers. You will be shown what is in the file '
                      'and asked to confirm, and a safety copy of your '
                      'current data is saved first.',
                      style: TextStyle(fontSize: 11.5, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            AppButton.secondary(
              text: 'Choose a Backup File…',
              icon: Icons.upload_file_outlined,
              isLoading: _isRestoring,
              onPressed: isBusy ? null : _pickAndRestore,
            ),
          ],
        ),
      );

  Widget _existingBackupsCard(bool isBusy) {
    final theme = Theme.of(context);
    final recent = _existingBackups.take(6).toList();

    return SectionCard(
      title: 'Recent Backups',
      subtitle: 'In your default backup folder',
      icon: Icons.folder_outlined,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < recent.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 18),
            ListTile(
              dense: true,
              leading: const Icon(Icons.description_outlined, size: 18),
              title: Text(
                p.basename(recent[i].path),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Text(
                AppDateUtils.formatDateTime(
                  (recent[i] as File).lastModifiedSync(),
                ),
                style: const TextStyle(fontSize: 11),
              ),
              trailing: TextButton(
                onPressed:
                    isBusy ? null : () => _restoreFrom(recent[i].path),
                child: const Text('Restore'),
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 18),
            ),
          ],
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Text(
              'Copy these files to a USB drive or another computer for '
              'safekeeping.',
              style: TextStyle(
                fontSize: 11,
                color:
                    theme.colorScheme.onSurface.withValues(alpha: .5),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _resultCard(BackupResult result) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(10),
          border:
              Border.all(color: AppColors.success.withValues(alpha: .28)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.check_circle_outline,
              size: 19,
              color: AppColors.success,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    result.message,
                    style: const TextStyle(fontSize: 12.5, height: 1.5),
                  ),
                  if (result.mobileCount > 0 ||
                      result.billCount > 0 ||
                      result.customerCount > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${result.mobileCount} mobiles · '
                      '${result.billCount} bills · '
                      '${result.customerCount} customers',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context)
                            .colorScheme
                            .onSurface
                            .withValues(alpha: .6),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
}
