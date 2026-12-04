import 'package:flutter/material.dart';
import 'package:in_app_console/in_app_console.dart';

import 'iac_snapshot_detail_screen.dart';
import 'iac_snapshot_extension.dart';
import 'iac_snapshot_report.dart';
import 'iac_snapshot_ui_utils.dart';

class IacSnapshotWidget extends StatefulWidget {
  const IacSnapshotWidget({super.key, required this.extension});

  final IacSnapshotExtension extension;

  @override
  State<IacSnapshotWidget> createState() => _IacSnapshotWidgetState();
}

class _IacSnapshotWidgetState extends State<IacSnapshotWidget> {
  bool _capturing = false;

  Future<void> _capture() async {
    if (_capturing) return;
    setState(() => _capturing = true);
    try {
      await widget.extension.capture();
    } finally {
      if (mounted) setState(() => _capturing = false);
    }
  }

  void _openDetail(IacSnapshotReport report) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => IacSnapshotDetailScreen(report: report),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey[200]!),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ValueListenableBuilder<List<IacSnapshotReport>>(
          valueListenable: widget.extension.snapshots,
          builder: (context, snapshots, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _Header(),
                const Divider(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    key: const ValueKey('iac_snapshot_capture_button'),
                    onPressed: _capturing ? null : _capture,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black87,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    icon: _capturing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.camera_alt_outlined, size: 18),
                    label: Text(_capturing ? 'Capturing...' : 'Take Snapshot'),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Snapshots (${snapshots.length})',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                    if (snapshots.isNotEmpty)
                      GestureDetector(
                        onTap: widget.extension.clearSnapshots,
                        child: Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: Colors.grey[400],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (snapshots.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'No snapshots yet',
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey[400],
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                else
                  ...snapshots.map(
                    (report) => _SnapshotTile(
                      report: report,
                      onTap: () => _openDetail(report),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.camera_alt_outlined, color: Colors.black87, size: 28),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Snapshot',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              Text(
                'Logs and extension data at a point in time',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SnapshotTile extends StatelessWidget {
  const _SnapshotTile({required this.report, required this.onTap});

  final IacSnapshotReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final errorCount = report.countOf(InAppLoggerType.error);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(Icons.description_outlined, size: 18, color: Colors.grey[600]),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatDateTime(report.capturedAt),
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${pluralize(report.logs.length, 'log')} · '
                    '${pluralize(report.extensionData.length, 'extension')}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                  ),
                ],
              ),
            ),
            if (errorCount > 0)
              Container(
                margin: const EdgeInsets.only(right: 6),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  pluralize(errorCount, 'error'),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ),
            Icon(Icons.chevron_right, size: 18, color: Colors.grey[300]),
          ],
        ),
      ),
    );
  }
}
