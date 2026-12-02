import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../network/connectivity_service.dart';
import '../sync/sync_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Custom component: a small chip in the app bar that always shows the data state:
/// Offline · Syncing · N to sync · Sync error · Synced. Tapping it opens a sheet with details
/// and a "Sync now" button. It listens to [SyncService] and [ConnectivityService] through Provider.
class SyncStatusChip extends StatelessWidget {
  const SyncStatusChip({super.key});

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final online = context.watch<ConnectivityService>().isOnline;
    final scheme = Theme.of(context).colorScheme;
    final pending = sync.pendingCount;

    final (IconData icon, String label, Color color) = !online
        ? (Icons.cloud_off_rounded, pending > 0 ? 'Offline · $pending' : 'Offline', scheme.outline)
        : switch (sync.state) {
            SyncState.syncing => (Icons.sync_rounded, 'Syncing', scheme.primary),
            SyncState.error => (Icons.sync_problem_rounded, 'Sync error', scheme.error),
            SyncState.offline => (Icons.cloud_off_rounded, 'No server', scheme.outline),
            SyncState.idle when pending > 0 => (Icons.cloud_upload_outlined, '$pending to sync', AppTheme.warning),
            SyncState.idle => (Icons.cloud_done_rounded, 'Synced', AppTheme.success),
          };

    return Semantics(
      button: true,
      label: 'Sync status: $label',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => showSyncDetails(context),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (sync.state == SyncState.syncing && online)
              SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2, color: color))
            else
              Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
          ]),
        ),
      ),
    );
  }
}

Future<void> showSyncDetails(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => const _SyncDetailsSheet(),
    );

class _SyncDetailsSheet extends StatelessWidget {
  const _SyncDetailsSheet();

  @override
  Widget build(BuildContext context) {
    final sync = context.watch<SyncService>();
    final connectivity = context.watch<ConnectivityService>();
    final last = sync.lastSyncedAt;
    final report = sync.lastReport;
    final text = Theme.of(context).textTheme;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Sync', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'FitForge saves everything on your phone first and sends it to the server when you are online.',
              style: text.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            _row(context, Icons.wifi, 'Connection',
                connectivity.forceOffline ? 'Offline mode (Settings)' : (connectivity.hasNetwork ? 'Online' : 'No network')),
            _row(context, Icons.pending_actions, 'Waiting to upload', '${sync.pendingCount} change(s)'),
            _row(context, Icons.history, 'Last synced',
                last == null ? 'Never' : '${Fmt.relativeDay(last)} at ${Fmt.time(last)}'),
            if (report != null && report.conflicts > 0)
              _row(context, Icons.merge_type, 'Conflicts resolved', '${report.conflicts} (newer server copy kept)'),
            if (sync.lastError != null) _row(context, Icons.error_outline, 'Last error', sync.lastError!),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: connectivity.isOnline && sync.state != SyncState.syncing ? () => sync.syncNow() : null,
                icon: const Icon(Icons.sync),
                label: Text(sync.state == SyncState.syncing ? 'Syncing…' : 'Sync now'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(BuildContext context, IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 12),
          Expanded(child: Text(label)),
          const SizedBox(width: 12),
          Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600))),
        ]),
      );
}
