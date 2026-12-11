import 'dart:async';

import 'package:flutter/material.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_rs.dart';
import 'package:iac_network_inspector_ext/src/external/iac_network_inspector_ext.dart';
import 'package:iac_network_inspector_ext/src/impl/iac_network_inspector_extension.dart';
import 'package:iac_network_inspector_ext/src/ui/iac_network_detail_screen.dart';
import 'package:iac_network_inspector_ext/src/ui/widgets/network_list_item.dart';

/// Screen to display list of network requests
class IacNetworkInspectorScreen extends StatefulWidget {
  const IacNetworkInspectorScreen({
    required this.extension,
    super.key,
  });

  final IacNetworkInspectorExt extension;

  @override
  State<IacNetworkInspectorScreen> createState() =>
      _IacNetworkInspectorScreenState();
}

/// A captured request with its search key, computed once.
class _Entry {
  _Entry(this.data) : searchKey = data.url.toLowerCase();

  final IacNetworkRS data;
  final String searchKey;
}

class _IacNetworkInspectorScreenState extends State<IacNetworkInspectorScreen> {
  /// Time after the last keystroke before the list is filtered.
  static const _searchDebounce = Duration(milliseconds: 200);

  /// Every captured request, oldest first. Requests are appended as they
  /// arrive, instead of copying and filtering the whole history on each
  /// rebuild.
  final List<_Entry> _entries = [];

  /// The entries matching the search and filters, oldest first.
  List<_Entry> _visible = [];

  final Set<String> _tags = {};
  final Set<String> _methods = {};
  StreamSubscription<IacNetworkRS>? _subscription;
  Timer? _debounce;

  String _searchQuery = '';
  String? _selectedTag;
  String? _selectedMethod;

  @override
  void initState() {
    super.initState();
    for (final data in widget.extension.history) {
      _addEntry(_Entry(data));
    }
    _visible = List.of(_entries);
    _subscription = widget.extension.stream.listen(_onRequest);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  void _addEntry(_Entry entry) {
    _entries.add(entry);
    _tags.add(entry.data.dioTag);
    _methods.add(entry.data.request.method);
  }

  void _onRequest(IacNetworkRS data) {
    final entry = _Entry(data);
    setState(() {
      _addEntry(entry);
      if (_matches(entry)) _visible.add(entry);
      _dropBeyondHistoryLimit();
    });
  }

  /// Mirrors the extension dropping its oldest requests when it keeps only
  /// the latest ones.
  void _dropBeyondHistoryLimit() {
    final extension = widget.extension;
    final max =
        extension is IacNetworkInspectorExtImpl ? extension.maxHistory : null;
    if (max == null || _entries.length <= max) return;
    final dropped = _entries.sublist(0, _entries.length - max).toSet();
    _entries.removeRange(0, _entries.length - max);
    // The visible entries keep the order of [_entries], so the dropped ones
    // come first.
    var count = 0;
    while (count < _visible.length && dropped.contains(_visible[count])) {
      count++;
    }
    _visible.removeRange(0, count);
  }

  bool _matches(_Entry entry) =>
      (_searchQuery.isEmpty || entry.searchKey.contains(_searchQuery)) &&
      (_selectedTag == null || entry.data.dioTag == _selectedTag) &&
      (_selectedMethod == null || entry.data.request.method == _selectedMethod);

  /// Recomputes the visible entries from [from], every entry by default.
  void _applyFilters({List<_Entry>? from}) {
    _visible = (from ?? _entries).where(_matches).toList();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(_searchDebounce, () {
      final query = value.toLowerCase();
      // A query extending the previous one only narrows the results, so only
      // the current results need filtering.
      final narrows = _searchQuery.isNotEmpty && query.startsWith(_searchQuery);
      setState(() {
        _searchQuery = query;
        _applyFilters(from: narrows ? _visible : null);
      });
    });
  }

  void _clearHistory() {
    widget.extension.clearHistory();
    setState(() {
      _entries.clear();
      _visible = [];
      _tags.clear();
      _methods.clear();
      _selectedTag = null;
      _selectedMethod = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Network Inspector',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 17),
        ),
        titleSpacing: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, thickness: 1, color: Colors.grey[200]),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: _clearHistory,
            tooltip: 'Clear History',
          ),
        ],
      ),
      body: Column(
        children: [
          _buildSearchBar(),
          _buildFilters(),
          Expanded(
            child: _visible.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.wifi_off_outlined,
                            size: 48, color: Colors.grey[300]),
                        const SizedBox(height: 12),
                        Text(
                          _entries.isEmpty
                              ? 'No requests captured yet'
                              : 'No requests match the search',
                          style:
                              TextStyle(fontSize: 15, color: Colors.grey[400]),
                        ),
                      ],
                    ),
                  )
                // Builds only the requests on screen, newest first.
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    itemCount: _visible.length,
                    itemBuilder: (context, index) {
                      final networkData =
                          _visible[_visible.length - 1 - index].data;
                      return NetworkListItem(
                        networkData: networkData,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (context) => IacNetworkDetailScreen(
                                networkData: networkData,
                              ),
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
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Colors.white,
      child: TextField(
        onChanged: _onSearchChanged,
        decoration: InputDecoration(
          hintText: 'Search URL...',
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
          prefixIcon: Icon(Icons.search, color: Colors.grey[400], size: 20),
          filled: true,
          fillColor: Colors.grey[50],
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey[200]!),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: Colors.grey[400]!, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _buildFilters() {
    final allTags = _tags.toList();
    final allMethods = _methods.toList();

    if (allTags.isEmpty && allMethods.isEmpty) return const SizedBox.shrink();

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      color: Colors.white,
      // A filter moves to the next line when both do not fit.
      child: Wrap(
        spacing: 16,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (allTags.isNotEmpty)
            _buildFilter(
              label: 'Tag: ',
              value: _selectedTag,
              options: allTags,
              onChanged: (value) => setState(() {
                _selectedTag = value;
                _applyFilters();
              }),
            ),
          if (allMethods.isNotEmpty)
            _buildFilter(
              label: 'Method: ',
              value: _selectedMethod,
              options: allMethods,
              onChanged: (value) => setState(() {
                _selectedMethod = value;
                _applyFilters();
              }),
            ),
        ],
      ),
    );
  }

  /// A labelled dropdown that shortens its value with an ellipsis instead of
  /// overflowing when it is wider than the line.
  Widget _buildFilter({
    required String label,
    required String? value,
    required List<String> options,
    required ValueChanged<String?> onChanged,
  }) {
    Widget option(String text, {Color? color}) => Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: color),
        );

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[500])),
        Flexible(
          child: IntrinsicWidth(
            child: DropdownButton<String?>(
              value: value,
              isExpanded: true,
              hint: option('All', color: Colors.grey[600]),
              underline: const SizedBox.shrink(),
              isDense: true,
              dropdownColor: Colors.white,
              items: [
                DropdownMenuItem(
                  value: null,
                  child: option('All', color: Colors.grey[600]),
                ),
                ...options.map((text) =>
                    DropdownMenuItem(value: text, child: option(text))),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}
