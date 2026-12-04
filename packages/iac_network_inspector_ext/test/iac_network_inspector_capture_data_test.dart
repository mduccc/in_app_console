import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:iac_network_inspector_ext/iac_network_inspector_ext.dart';
import 'package:iac_network_inspector_ext/src/impl/iac_network_inspector_extension.dart';
import 'package:in_app_console/in_app_console.dart';

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('GIVEN an IacNetworkInspectorExt inspecting a Dio instance', () {
    late IacNetworkInspectorExt extension;
    late Dio dio;
    late DioAdapter dioAdapter;

    setUp(() {
      extension = IacNetworkInspectorExt();
      extension.onInit(_FakeExtensionContext());
      dio = Dio();
      dioAdapter = DioAdapter(dio: dio);
      extension.addDio(DioWrapper(dio: dio, tag: 'TestAPI'));
    });

    test('WHEN no request was made THEN captureData returns zero totals',
        () async {
      // Act
      final data = await extension.captureData();

      // Assert
      expect(data, {
        'total_requests': 0,
        'failed_requests': 0,
        'requests': <Map<String, dynamic>>[],
      });
    });

    test(
        'WHEN requests succeed and fail THEN captureData returns totals and summaries without headers or bodies',
        () async {
      // Arrange
      dioAdapter
        ..onGet(
          'https://api.example.com/users',
          (server) => server.reply(200, {'users': []}),
        )
        ..onPost(
          'https://api.example.com/login',
          (server) => server.reply(401, {'message': 'Unauthorized'}),
          data: {'password': 'secret'},
        );
      await dio.get('https://api.example.com/users');
      await dio.post('https://api.example.com/login', data: {
        'password': 'secret'
      }).catchError((_) => Response(requestOptions: RequestOptions()));
      await Future<void>.delayed(Duration.zero);

      // Act
      final data = await extension.captureData();

      // Assert
      expect(data['total_requests'], 2);
      expect(data['failed_requests'], 1);
      final requests = data['requests'] as List;
      expect(requests[0]['tag'], 'TestAPI');
      expect(requests[0]['method'], 'GET');
      expect(requests[0]['url'], contains('/users'));
      expect(requests[0]['status_code'], 200);
      expect(requests[0]['duration_ms'], isA<int>());
      expect(DateTime.tryParse(requests[0]['sent_time'] as String), isNotNull);
      expect(requests[1]['method'], 'POST');
      expect(requests[1]['status_code'], 401);
      expect(requests[1]['error'], isA<String>());
      expect(requests[1].toString(), isNot(contains('secret')));
    });

    test(
        'WHEN a response is delayed THEN sent_time is the time the request was sent',
        () async {
      // Arrange
      dioAdapter.onGet(
        'https://api.example.com/slow',
        (server) => server.reply(
          200,
          {},
          delay: const Duration(milliseconds: 300),
        ),
      );
      final before = DateTime.now();
      await dio.get('https://api.example.com/slow');
      await Future<void>.delayed(Duration.zero);

      // Act
      final data = await extension.captureData();

      // Assert
      final request = (data['requests'] as List).single;
      final sentTime = DateTime.parse(request['sent_time'] as String);
      expect(sentTime.difference(before).inMilliseconds, lessThan(150));
      expect(request['duration_ms'], greaterThanOrEqualTo(300));
    });

    test(
        'WHEN more requests than captureLimit were made THEN only the latest are summarised',
        () async {
      // Arrange
      const total = IacNetworkInspectorExtImpl.captureLimit + 5;
      for (var i = 0; i < total; i++) {
        dioAdapter.onGet(
          'https://api.example.com/items/$i',
          (server) => server.reply(200, {}),
        );
        await dio.get('https://api.example.com/items/$i');
      }
      await Future<void>.delayed(Duration.zero);

      // Act
      final data = await extension.captureData();

      // Assert
      final requests = data['requests'] as List;
      expect(data['total_requests'], total);
      expect(requests.length, IacNetworkInspectorExtImpl.captureLimit);
      expect(requests.first['url'], endsWith('/items/5'));
      expect(requests.last['url'], endsWith('/items/${total - 1}'));
    });
  });
}
