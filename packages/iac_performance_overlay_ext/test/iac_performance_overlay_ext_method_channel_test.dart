import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext_method_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  MethodChannelIacPerformanceOverlayExt platform =
      MethodChannelIacPerformanceOverlayExt();
  const MethodChannel channel = MethodChannel('iac_performance_overlay_ext');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      channel,
      (MethodCall methodCall) async {
        switch (methodCall.method) {
          case 'getCpuUsage':
            return 25.5;
          case 'getMemoryInfo':
            return {'usedMem': 1024, 'totalMem': 4096};
          default:
            return null;
        }
      },
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('getCpuUsage', () async {
    expect(await platform.getCpuUsage(), 25.5);
  });

  test('getMemoryInfo', () async {
    expect(
      await platform.getMemoryInfo(),
      {'usedMem': 1024, 'totalMem': 4096},
    );
  });
}
