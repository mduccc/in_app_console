import 'package:flutter_test/flutter_test.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext_method_channel.dart';
import 'package:iac_performance_overlay_ext/iac_performance_overlay_ext_platform_interface.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockIacPerformanceOverlayExtPlatform
    with MockPlatformInterfaceMixin
    implements IacPerformanceOverlayExtPlatform {
  @override
  Future<double?> getCpuUsage() => Future.value(25.5);

  @override
  Future<Map<String, int>?> getMemoryInfo() =>
      Future.value({'usedMem': 1024, 'totalMem': 4096});
}

void main() {
  final IacPerformanceOverlayExtPlatform initialPlatform =
      IacPerformanceOverlayExtPlatform.instance;

  tearDown(() {
    IacPerformanceOverlayExtPlatform.instance = initialPlatform;
  });

  test('$MethodChannelIacPerformanceOverlayExt is the default instance', () {
    expect(
      initialPlatform,
      isInstanceOf<MethodChannelIacPerformanceOverlayExt>(),
    );
  });

  test('getCpuUsage returns mocked value', () async {
    final fakePlatform = MockIacPerformanceOverlayExtPlatform();
    IacPerformanceOverlayExtPlatform.instance = fakePlatform;

    expect(await IacPerformanceOverlayExtPlatform.instance.getCpuUsage(), 25.5);
  });

  test('getMemoryInfo returns mocked value', () async {
    final fakePlatform = MockIacPerformanceOverlayExtPlatform();
    IacPerformanceOverlayExtPlatform.instance = fakePlatform;

    expect(
      await IacPerformanceOverlayExtPlatform.instance.getMemoryInfo(),
      {'usedMem': 1024, 'totalMem': 4096},
    );
  });
}
