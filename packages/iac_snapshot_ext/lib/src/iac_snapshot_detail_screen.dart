import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:in_app_console/in_app_console.dart';

import 'iac_snapshot_report.dart';
import 'iac_snapshot_ui_utils.dart';

/// Shows the content of a single [IacSnapshotReport]: summary, data shared by
/// extensions and logs (newest first).
class IacSnapshotDetailScreen extends StatefulWidget {
  const IacSnapshotDetailScreen({super.key, required this.report});

  final IacSnapshotReport report;

  @override
  State<IacSnapshotDetailScreen> createState() =>
      _IacSnapshotDetailScreenState();
}

class _IacSnapshotDetailScreenState extends State<IacSnapshotDetailScreen> {
  bool _copied = false;

  Future<void> _copyJson() async {
    await Clipboard.setData(ClipboardData(text: widget.report.toJsonString()));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final report = widget.report;
    final logs = report.logs.reversed.toList();

    final header = <Widget>[
      const _SectionTitle(title: 'Summary'),
      _SummaryCard(report: report),
      const SizedBox(height: 20),
      _SectionTitle(title: 'Extensions (${report.extensionData.length})'),
      if (report.extensionData.isEmpty)
        const _EmptyState(message: 'No extension shared data')
      else
        ...report.extensionData.entries.map(
          (entry) => _ExtensionDataCard(id: entry.key, data: entry.value),
        ),
      const SizedBox(height: 20),
      _SectionTitle(title: 'Logs (${logs.length})'),
      if (logs.isEmpty) const _EmptyState(message: 'No logs'),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Snapshot',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
            ),
            Text(
              formatDateTime(report.capturedAt),
              style: TextStyle(
                  fontSize: 12, color: colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Copy JSON',
            onPressed: _copyJson,
            icon: Icon(
              _copied ? Icons.check : Icons.copy_outlined,
              color: _copied ? Colors.green : null,
            ),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: header.length + logs.length,
        itemBuilder: (context, index) => index < header.length
            ? header[index]
            : _LogEntry(log: logs[index - header.length]),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.bold,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Text(
        message,
        style: TextStyle(
          fontSize: 13,
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.report});

  final IacSnapshotReport report;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          _SummaryRow(
            label: 'Captured at',
            value: formatDateTime(report.capturedAt),
          ),
          _SummaryRow(label: 'Logs', value: '${report.logs.length}'),
          for (final type in InAppLoggerType.values)
            _SummaryRow(
              label: '  ${type.name}',
              value: '${report.countOf(type)}',
              valueColor: logTypeColor(type),
            ),
          _SummaryRow(
            label: 'Extensions',
            value: '${report.extensionData.length}',
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                  fontSize: 13, color: colorScheme.onSurfaceVariant),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: valueColor ?? colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExtensionDataCard extends StatelessWidget {
  const _ExtensionDataCard({required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final json = const JsonEncoder.withIndent('  ').convert(data);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            id,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          SelectableText(
            json,
            style: TextStyle(
              fontSize: 11,
              color: colorScheme.onSurface,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _LogEntry extends StatelessWidget {
  const _LogEntry({required this.log});

  final InAppLoggerData log;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = logTypeColor(log.type);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  log.type.name.toUpperCase(),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
              if (log.label != null) ...[
                const SizedBox(width: 6),
                Text(
                  log.label!,
                  style: TextStyle(
                      fontSize: 11, color: colorScheme.onSurfaceVariant),
                ),
              ],
              const Spacer(),
              Text(
                formatTime(log.timestamp),
                style: TextStyle(
                    fontSize: 11, color: colorScheme.onSurfaceVariant),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(log.message, style: const TextStyle(fontSize: 13)),
          if (log.error != null) ...[
            const SizedBox(height: 4),
            Text(
              log.error.toString(),
              style: TextStyle(fontSize: 12, color: Colors.red[400]),
            ),
          ],
        ],
      ),
    );
  }
}
