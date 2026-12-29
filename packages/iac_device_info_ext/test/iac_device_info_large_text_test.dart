import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_device_info_ext/src/iac_device_info_model.dart';
import 'package:iac_device_info_ext/src/iac_device_info_widget.dart';

/// Shows [child] on a 393 pt wide screen with text scale 2.0, inside the
/// padding of an extension panel. Flutter fails the test on any overflow.
Future<void> pumpLargeText(WidgetTester tester, Widget child) async {
  tester.view.physicalSize = const Size(393 * 3, 852 * 3);
  tester.view.devicePixelRatio = 3;
  tester.platformDispatcher.textScaleFactorTestValue = 2.0;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: child,
      ),
    ),
  ));
}

void main() {
  group('GIVEN the Device Info panel', () {
    testWidgets(
        'WHEN shown with text scale 2.0 on a 393 pt wide screen THEN nothing overflows',
        (tester) async {
      // Act
      await pumpLargeText(
        tester,
        IacDeviceInfoWidget(
          deviceInfoFuture: Future.value(const IacDeviceInfoModel(
            platform: 'iOS',
            osVersion: '27.0',
            model: 'iPhone18,1',
            manufacturer: 'Apple',
            architecture: 'arm64',
            totalRam: '8.0 GB',
          )),
        ),
      );
      await tester.pump();

      // Assert
      expect(find.text('Device Info'), findsOneWidget);
    });
  });
}
