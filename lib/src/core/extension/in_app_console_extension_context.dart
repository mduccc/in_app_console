import 'package:in_app_console/in_app_console.dart';

/// The abstract class define the context of the [InAppConsole] to the extensions.
///
/// It's purpose is to provide access to the data owned by the console, such as
/// the stream, the history and the registered extensions.
///
abstract class InAppConsoleExtensionContext {
  /// Provides access to the stream of in app logger data.
  ///
  Stream<InAppLoggerData> get stream;

  /// Provides access to the history of in app logger data.
  ///
  List<InAppLoggerData> get history;

  /// Provides read-only access to the registered extensions, in registration
  /// order.
  ///
  /// Data owned by an extension is read from the extension itself, e.g. via
  /// [InAppConsoleExtension.captureData].
  ///
  List<InAppConsoleExtension> get extensions;
}
