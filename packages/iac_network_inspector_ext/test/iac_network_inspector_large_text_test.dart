import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:iac_network_inspector_ext/iac_network_inspector_ext.dart';
import 'package:iac_network_inspector_ext/src/ui/iac_network_inspector_screen.dart';
import 'package:in_app_console/in_app_console.dart';

/// Shows [child] on a 393 pt wide screen with text scale 2.0, inside the
/// padding of an extension panel. Flutter fails the test on any overflow.
Future<void> pumpLargeText(WidgetTester tester, Widget child,
    {bool scrollable = true}) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    home: scrollable
        ? Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: child,
            ),
          )
        : child,
  ));
}

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('GIVEN the Network Inspector screen with requests of two APIs', () {
    testWidgets(
        'WHEN shown with text scale 2.0 on a 393 pt wide screen THEN nothing overflows',
        (tester) async {
      // Arrange
      final extension = IacNetworkInspectorExt()
        ..onInit(_FakeExtensionContext());
      final auth = Dio();
      final payment = Dio();
      DioAdapter(dio: auth)
          .onGet('https://api.example.com/users/1', (s) => s.reply(200, {}));
      DioAdapter(dio: payment).onPost(
          'https://api.example.com/payments', (s) => s.reply(201, {}),
          data: Matchers.any);
      extension
        ..addDio(DioWrapper(dio: auth, tag: 'Auth API'))
        ..addDio(DioWrapper(dio: payment, tag: 'Payment API'));
      await tester.runAsync(() async {
        await auth.get<dynamic>('https://api.example.com/users/1');
        await payment
            .post<dynamic>('https://api.example.com/payments', data: {'a': 1});
      });

      // Act
      await pumpLargeText(
        tester,
        IacNetworkInspectorScreen(extension: extension),
        scrollable: false,
      );
      await tester.pump();

      // Assert
      expect(find.text('Method: '), findsOneWidget);
    });
  });
}
