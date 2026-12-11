import 'package:iac_network_inspector_ext/src/core/iac_network_inspector_workflow.dart';
import 'package:iac_network_inspector_ext/src/impl/iac_network_inspector_extension.dart';
import 'package:iac_network_inspector_ext/src/impl/iac_network_interceptor_impl.dart';
import 'package:in_app_console/in_app_console.dart';

abstract class IacNetworkInspectorExt
    implements InAppConsoleExtension, IacNetworkInspectorExtWorkflow {
  /// Creates a network inspector. It keeps every request by default; pass
  /// [maxHistory] to keep only the latest requests and drop older ones.
  factory IacNetworkInspectorExt({int? maxHistory}) =>
      IacNetworkInspectorExtImpl(IacNetworkInterceptorImpl(),
          maxHistory: maxHistory);
}
