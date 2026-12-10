import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:iac_network_inspector_ext/iac_network_inspector_ext.dart';
import 'package:iac_network_inspector_ext/src/core/iac_network_interceptor.dart';
import 'package:in_app_console/in_app_console.dart';

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _url = 'https://api.example.com/ping';

void main() {
  late Dio dio;

  setUp(() {
    dio = Dio();
    DioAdapter(dio: dio).onGet(_url, (server) => server.reply(200, {'ok': 1}));
  });

  Future<void> request([String url = _url]) async {
    await dio.get<dynamic>(url);
    await Future<void>.delayed(Duration.zero);
  }

  group('GIVEN an IacNetworkInspectorExt that was unregistered', () {
    late IacNetworkInspectorExt extension;

    setUp(() {
      extension = IacNetworkInspectorExt()
        ..addDio(DioWrapper(dio: dio, tag: 'TestAPI'))
        ..onInit(_FakeExtensionContext())
        ..onDispose();
    });

    test('WHEN a request is made THEN it is not captured', () async {
      // Act
      await request();

      // Assert
      expect(extension.history, isEmpty);
    });

    test(
        'WHEN it is registered again THEN requests are captured once without errors',
        () async {
      // Arrange
      extension.onInit(_FakeExtensionContext());

      // Act
      await request();

      // Assert
      expect(extension.history, hasLength(1));
      expect(dio.interceptors.whereType<IacNetworkInterceptor>(), hasLength(1));
    });
  });

  group('GIVEN an IacNetworkInspectorExt keeping at most 3 requests', () {
    test('WHEN 5 requests are made THEN only the latest 3 are kept', () async {
      // Arrange
      final adapter = DioAdapter(dio: dio);
      for (var i = 0; i < 5; i++) {
        adapter.onGet('$_url/$i', (server) => server.reply(200, {'i': i}));
      }
      final extension = IacNetworkInspectorExt(maxHistory: 3)
        ..addDio(DioWrapper(dio: dio, tag: 'TestAPI'))
        ..onInit(_FakeExtensionContext());

      // Act
      for (var i = 0; i < 5; i++) {
        await request('$_url/$i');
      }

      // Assert
      expect(
        extension.history.map((rs) => rs.url),
        ['$_url/2', '$_url/3', '$_url/4'],
      );
      expect((await extension.captureData())['total_requests'], 3);
    });
  });
}
