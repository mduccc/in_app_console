import 'dart:convert';
import 'dart:isolate';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_rs.dart';
import 'package:iac_network_inspector_ext/src/utils/curl_generator.dart';

/// Screen to display detailed information about a network request
class IacNetworkDetailScreen extends StatefulWidget {
  const IacNetworkDetailScreen({
    required this.networkData,
    super.key,
  });

  final IacNetworkRS networkData;

  @override
  State<IacNetworkDetailScreen> createState() => _IacNetworkDetailScreenState();
}

class _IacNetworkDetailScreenState extends State<IacNetworkDetailScreen> {
  bool _copied = false;

  /// The bodies, formatted once; `null` while formatting.
  _FormattedBody? _requestBody;
  _FormattedBody? _responseBody;

  @override
  void initState() {
    super.initState();
    _formatBodies();
  }

  Future<void> _formatBodies() async {
    final bodies = await Future.wait([
      _FormattedBody.of(widget.networkData.request.body),
      _FormattedBody.of(widget.networkData.response.body),
    ]);
    if (!mounted) return;
    setState(() {
      _requestBody = bodies[0];
      _responseBody = bodies[1];
    });
  }

  Future<void> _copyAsCurl() async {
    final curlCommand = CurlGenerator.generate(widget.networkData);
    await Clipboard.setData(ClipboardData(text: curlCommand));
    if (!mounted) return;
    setState(() => _copied = true);
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) setState(() => _copied = false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: theme.scaffoldBackgroundColor,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Request Details',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
        ),
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(
            height: 1,
            thickness: 1,
            color: colorScheme.outlineVariant,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(_copied ? Icons.check : Icons.copy,
                color: _copied ? Colors.green : null),
            onPressed: _copyAsCurl,
            tooltip: 'Copy as CURL',
          ),
        ],
      ),
      // Slivers: a body is laid out line by line, only the visible lines.
      body: SelectionArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                      child: _buildOverviewSection(colorScheme)),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  _buildRequestSection(colorScheme),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                  _buildResponseSection(colorScheme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOverviewSection(ColorScheme colorScheme) {
    final request = widget.networkData.request;
    final response = widget.networkData.response;

    return Card(
      // No margin: aligned with the request and response sections.
      margin: EdgeInsets.zero,
      color: colorScheme.surface,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Overview',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const Divider(),
            _buildInfoRow('Method', request.method),
            _buildInfoRow('URL', widget.networkData.url),
            _buildInfoRow('Tag', widget.networkData.dioTag),
            if (response.statusCode != null)
              _buildInfoRow('Status', '${response.statusCode}'),
            _buildInfoRow('Duration', '${response.duration}ms'),
            _buildInfoRow('Sent Time', request.sentTime.toString()),
            _buildInfoRow('Received Time', response.receivedTime.toString()),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestSection(ColorScheme colorScheme) {
    final request = widget.networkData.request;

    return _buildSectionSliver(
      colorScheme: colorScheme,
      title: 'Request',
      children: [
        // Query Parameters
        if (request.queryParameters.isNotEmpty) ...[
          const Text(
            'Query Parameters',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          _buildKeyValueList(colorScheme, request.queryParameters),
          const SizedBox(height: 16),
        ],
        // Headers
        const Text(
          'Headers',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        _buildKeyValueList(colorScheme, request.headers),
        if (request.body != null) const SizedBox(height: 16),
      ],
      hasBody: request.body != null,
      body: _requestBody,
    );
  }

  Widget _buildResponseSection(ColorScheme colorScheme) {
    final response = widget.networkData.response;

    return _buildSectionSliver(
      colorScheme: colorScheme,
      title: 'Response',
      children: [
        // Error if present
        if (response.error != null) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.error.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: colorScheme.error),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Error',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.error,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  response.error!.message,
                  style: TextStyle(color: colorScheme.error),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
        // Headers
        if (response.headers != null) ...[
          const Text(
            'Headers',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          _buildResponseHeaders(colorScheme, response.headers!),
          const SizedBox(height: 16),
        ],
      ],
      hasBody: response.body != null,
      body: _responseBody,
    );
  }

  /// A card-like section: [title], [children], then the body if [hasBody].
  Widget _buildSectionSliver({
    required ColorScheme colorScheme,
    required String title,
    required List<Widget> children,
    required bool hasBody,
    required _FormattedBody? body,
  }) {
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.all(16),
        sliver: SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                        fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Divider(),
                  ...children,
                ],
              ),
            ),
            if (hasBody) ...[
              SliverToBoxAdapter(
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Body',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy, size: 18),
                      tooltip: 'Copy body',
                      visualDensity: VisualDensity.compact,
                      onPressed: body == null
                          ? null
                          : () =>
                              Clipboard.setData(ClipboardData(text: body.text)),
                    ),
                  ],
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              _buildBodySliver(colorScheme, body),
            ],
          ],
        ),
      ),
    );
  }

  /// The body, one line per item, so that only the visible lines are laid out.
  Widget _buildBodySliver(ColorScheme colorScheme, _FormattedBody? body) {
    if (body == null) {
      return const SliverToBoxAdapter(child: LinearProgressIndicator());
    }
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      sliver: SliverPadding(
        padding: const EdgeInsets.all(12),
        sliver: SliverList.builder(
          itemCount: body.lines.length,
          itemBuilder: (context, index) => Text(
            body.lines[index],
            style: const TextStyle(fontFamily: 'monospace'),
          ),
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              '$label:',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Expanded(
            child: SelectableRegion(
              focusNode: FocusNode(),
              selectionControls: MaterialTextSelectionControls(),
              child: Text(value),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyValueList(ColorScheme colorScheme, Map<String, dynamic> map) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: map.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: SelectableRegion(
                    focusNode: FocusNode(),
                    selectionControls: MaterialTextSelectionControls(),
                    child: Text(
                      entry.key,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: SelectableRegion(
                    focusNode: FocusNode(),
                    selectionControls: MaterialTextSelectionControls(),
                    child: Text(entry.value.toString()),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildResponseHeaders(
    ColorScheme colorScheme,
    Map<String, List<String>> headers,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: headers.entries.map((entry) {
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: SelectableRegion(
                    focusNode: FocusNode(),
                    selectionControls: MaterialTextSelectionControls(),
                    child: Text(
                      entry.key,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: SelectableRegion(
                    focusNode: FocusNode(),
                    selectionControls: MaterialTextSelectionControls(),
                    child: Text(entry.value.join(', ')),
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

/// A request or response body formatted for display: pretty-printed JSON
/// when possible, split into lines.
class _FormattedBody {
  const _FormattedBody(this.text, this.lines);

  /// The formatted body, e.g. to copy.
  final String text;

  /// [text] split into lines; very long lines are split into chunks, so that
  /// each line stays cheap to lay out.
  final List<String> lines;

  static const _maxLineLength = 2000;

  /// Formats [data]; `null` when there is no body. Bodies that may be large
  /// (JSON objects, long strings) are formatted in another isolate, so that
  /// opening the screen does not block the UI.
  static Future<_FormattedBody?> of(Object? data) async {
    if (data == null) return null;
    final mayBeLarge =
        data is String ? data.length > 20000 : data is Map || data is List;
    if (mayBeLarge) {
      try {
        return await Isolate.run(() => _format(data));
      } catch (_) {
        // The body cannot be sent to another isolate: format it here.
      }
    }
    return _format(data);
  }

  static _FormattedBody _format(Object data) {
    String text;
    try {
      if (data is String) {
        try {
          text = const JsonEncoder.withIndent('  ').convert(jsonDecode(data));
        } catch (_) {
          text = data;
        }
      } else {
        text = const JsonEncoder.withIndent('  ').convert(data);
      }
    } catch (_) {
      text = data.toString();
    }

    final lines = <String>[];
    for (final line in text.split('\n')) {
      if (line.length <= _maxLineLength) {
        lines.add(line);
        continue;
      }
      for (var i = 0; i < line.length; i += _maxLineLength) {
        lines.add(line.substring(i, min(i + _maxLineLength, line.length)));
      }
    }
    return _FormattedBody(text, lines);
  }
}
