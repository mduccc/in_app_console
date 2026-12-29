import 'dart:async';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:iac_network_inspector_ext/src/core/iac_network_inspector_workflow.dart';
import 'package:iac_network_inspector_ext/src/core/iac_network_interceptor.dart';
import 'package:iac_network_inspector_ext/src/core/model/dio_wrapper.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_rs.dart';
import 'package:iac_network_inspector_ext/src/external/iac_network_inspector_ext.dart';
import 'package:iac_network_inspector_ext/src/impl/iac_network_interceptor_impl.dart';
import 'package:iac_network_inspector_ext/src/ui/iac_network_inspector_screen.dart';
import 'package:in_app_console/in_app_console.dart';

final class IacNetworkInspectorExtImpl
    implements
        InAppConsoleExtension,
        IacNetworkInspectorExt,
        IacNetworkInspectorExtWorkflow {
  IacNetworkInspectorExtImpl(this._interceptor, {this.maxHistory})
      : assert(maxHistory == null || maxHistory > 0);

  /// Number of requests kept in [history], older requests being dropped; `null`
  /// keeps every request.
  final int? maxHistory;

  final Map<int, DioWrapper> _dioInstancesByHashCode = {};
  final IacNetworkInterceptor _interceptor;
  final StreamController<IacNetworkRS> _streamController =
      StreamController<IacNetworkRS>.broadcast();
  final List<IacNetworkRS> _history = [];
  StreamSubscription<IacNetworkRS>? _interceptorSubscription;

  @override
  String get id => 'iac_network_inspector_ext';

  @override
  String get name => 'Network Inspector';

  @override
  String get description =>
      'An extension to inspect network requests made using Dio.';

  @override
  String get version => '3.0.0';

  @override
  Widget get icon => const Icon(Icons.network_check);

  @override
  Stream<IacNetworkRS> get stream => _streamController.stream;

  @override
  List<IacNetworkRS> get history => List.unmodifiable(_history);

  @override
  void onInit(InAppConsoleExtensionContext extensionContext) {
    // Registered again after onDispose: inspect the known Dio instances again.
    for (final wrapper in _dioInstancesByHashCode.values) {
      _attachInterceptor(wrapper.dio);
    }

    // Subscribe to interceptor stream and aggregate all network calls
    _interceptorSubscription?.cancel();
    _interceptorSubscription = _interceptor.onRequestIntercepted.listen((data) {
      _history.add(data);
      final max = maxHistory;
      if (max != null && _history.length > max) {
        _history.removeRange(0, _history.length - max);
      }
      _streamController.add(data);
    });
  }

  void _attachInterceptor(Dio dio) {
    if (!dio.interceptors.contains(_interceptor)) {
      dio.interceptors.add(_interceptor);
    }
  }

  @override
  Widget buildWidget(BuildContext context) {
    return StreamBuilder<IacNetworkRS>(
      stream: stream,
      builder: (context, snapshot) {
        return ListTile(
          leading: const Icon(Icons.network_check),
          title: const Text('Network Inspector'),
          subtitle: Text('${_history.length} requests captured'),
          trailing: const Icon(Icons.arrow_forward_ios),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => IacNetworkInspectorScreen(
                  extension: this as IacNetworkInspectorExt,
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Maximum number of requests shared by [captureData].
  static const captureLimit = 50;

  /// Shares request totals and a summary of the latest [captureLimit]
  /// requests (oldest first).
  ///
  /// Headers and bodies are excluded because they may contain credentials
  /// or personal data.
  @override
  Future<Map<String, dynamic>> captureData() async {
    final recent = _history.length > captureLimit
        ? _history.sublist(_history.length - captureLimit)
        : List<IacNetworkRS>.of(_history);
    return {
      'total_requests': _history.length,
      'failed_requests': _history.where((rs) => rs.response.hasError).length,
      'requests': recent.map(_summaryOf).toList(),
    };
  }

  static Map<String, dynamic> _summaryOf(IacNetworkRS rs) => {
        'tag': rs.dioTag,
        'method': rs.request.method,
        'url': rs.url,
        'status_code': rs.response.statusCode,
        'duration_ms': rs.response.duration,
        'sent_time': rs.request.sentTime.toIso8601String(),
        if (rs.response.error != null) 'error': rs.response.error!.message,
      };

  @override
  void onDispose() {
    // Stop inspecting. The Dio instances are kept, so that registering the
    // extension again inspects them again.
    for (final wrapper in _dioInstancesByHashCode.values) {
      wrapper.dio.interceptors.remove(_interceptor);
    }

    if (_interceptor is IacNetworkInterceptorImpl) {
      (_interceptor).clearPendingRequests();
    }

    _interceptorSubscription?.cancel();
    _interceptorSubscription = null;

    // Clear history
    _history.clear();
  }

  @override
  void addDio(DioWrapper dioWrapper) {
    if (_dioInstancesByHashCode.containsKey(dioWrapper.dio.hashCode)) {
      return;
    }

    // Add tag to Dio extra options for tracking
    dioWrapper.dio.options.extra['iac_dio_tag'] = dioWrapper.tag;

    // Add interceptor to Dio
    _attachInterceptor(dioWrapper.dio);

    // Store the wrapper (use dio.hashCode for consistent tracking)
    _dioInstancesByHashCode[dioWrapper.dio.hashCode] = dioWrapper;
  }

  @override
  void removeDio(DioWrapper dioWrapper) {
    if (_dioInstancesByHashCode.containsKey(dioWrapper.dio.hashCode)) {
      dioWrapper.dio.interceptors.remove(_interceptor);
      _dioInstancesByHashCode.remove(dioWrapper.dio.hashCode);
    }
  }

  @override
  void clearHistory() {
    _history.clear();
  }
}
