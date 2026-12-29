import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:iac_network_inspector_ext/iac_network_inspector_ext.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_request.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_response.dart';
import 'package:iac_network_inspector_ext/src/core/model/iac_network_rs.dart';
import 'package:iac_network_inspector_ext/src/ui/iac_network_detail_screen.dart';
import 'package:iac_network_inspector_ext/src/ui/iac_network_inspector_screen.dart';
import 'package:iac_network_inspector_ext/src/ui/widgets/network_list_item.dart';
import 'package:in_app_console/in_app_console.dart';

/// An inspector whose history and stream the test controls.
class _FakeInspector implements IacNetworkInspectorExt {
  _FakeInspector(this._history);

  final List<IacNetworkRS> _history;
  final _controller = StreamController<IacNetworkRS>.broadcast(sync: true);

  @override
  List<IacNetworkRS> get history => List.unmodifiable(_history);

  @override
  Stream<IacNetworkRS> get stream => _controller.stream;

  @override
  void clearHistory() => _history.clear();

  void capture(IacNetworkRS data) {
    _history.add(data);
    _controller.add(data);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeExtensionContext implements InAppConsoleExtensionContext {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

IacNetworkRS _request(int i, {String tag = 'Orders API', Object? body}) =>
    IacNetworkRS(
      url: 'https://api.example.com/orders/$i',
      dioTag: tag,
      request: IacNetworkRequest(
        method: 'GET',
        headers: const {},
        queryParameters: const {},
        sentTime: DateTime(2026, 1, 1),
      ),
      response: IacNetworkResponse(
        receivedTime: DateTime(2026, 1, 1),
        duration: 12,
        statusCode: 200,
        body: body,
      ),
    );

List<String> _shownUrls(WidgetTester tester) => tester
    .widgetList<NetworkListItem>(find.byType(NetworkListItem))
    .map((item) => item.networkData.url)
    .toList();

void main() {
  group('GIVEN the Network Inspector screen with 5,000 requests', () {
    late _FakeInspector inspector;

    setUp(() {
      inspector = _FakeInspector([for (var i = 0; i < 5000; i++) _request(i)]);
    });

    Future<void> open(WidgetTester tester) => tester.pumpWidget(
          MaterialApp(home: IacNetworkInspectorScreen(extension: inspector)),
        );

    testWidgets(
        'WHEN it opens THEN only the visible requests are built, newest first',
        (tester) async {
      // Act
      await open(tester);

      // Assert
      final urls = _shownUrls(tester);
      expect(urls.first, 'https://api.example.com/orders/4999');
      expect(urls.length, lessThan(30));
    });

    testWidgets(
        'WHEN a search is typed THEN the list is filtered once typing pauses',
        (tester) async {
      // Arrange
      await open(tester);

      // Act
      await tester.enterText(find.byType(TextField), 'orders/12');
      await tester.pump(const Duration(milliseconds: 100));
      final whileTyping = _shownUrls(tester);
      await tester.pump(const Duration(milliseconds: 200));

      // Assert
      expect(whileTyping.first, 'https://api.example.com/orders/4999');
      expect(whileTyping.any((url) => !url.contains('orders/12')), isTrue);
      final results = _shownUrls(tester);
      expect(results, isNotEmpty);
      expect(results.every((url) => url.contains('orders/12')), isTrue);
    });

    testWidgets(
        'WHEN the search is extended and then shortened THEN the results follow it',
        (tester) async {
      // Arrange
      await open(tester);
      await tester.enterText(find.byType(TextField), 'orders/12');
      await tester.pump(const Duration(milliseconds: 300));

      // Act
      await tester.enterText(find.byType(TextField), 'orders/129');
      await tester.pump(const Duration(milliseconds: 300));
      final extended = _shownUrls(tester);
      await tester.enterText(find.byType(TextField), 'orders/1');
      await tester.pump(const Duration(milliseconds: 300));

      // Assert
      expect(extended.every((url) => url.contains('orders/129')), isTrue);
      expect(_shownUrls(tester).first, 'https://api.example.com/orders/1999');
    });

    testWidgets(
        'WHEN a request of a new API arrives THEN it is shown first and its tag can be filtered',
        (tester) async {
      // Arrange
      await open(tester);

      // Act
      inspector.capture(_request(5000, tag: 'Payment API'));
      await tester.pump();

      // Assert
      expect(_shownUrls(tester).first, 'https://api.example.com/orders/5000');
      final tagFilter = tester
          .widgetList<DropdownButton<String?>>(
              find.byType(DropdownButton<String?>))
          .first;
      expect(
        tagFilter.items!.map((item) => item.value),
        containsAll(['Orders API', 'Payment API']),
      );
    });
  });

  group('GIVEN the Network Inspector screen of an inspector keeping 3 requests',
      () {
    testWidgets(
        'WHEN more requests arrive THEN the list drops the oldest like the inspector',
        (tester) async {
      // Arrange
      final dio = Dio();
      final adapter = DioAdapter(dio: dio);
      for (var i = 0; i < 5; i++) {
        adapter.onGet('https://api.example.com/orders/$i',
            (server) => server.reply(200, {'i': i}));
      }
      final inspector = IacNetworkInspectorExt(maxHistory: 3)
        ..addDio(DioWrapper(dio: dio, tag: 'Orders API'))
        ..onInit(_FakeExtensionContext());
      await tester.pumpWidget(
        MaterialApp(home: IacNetworkInspectorScreen(extension: inspector)),
      );

      // Act
      await tester.runAsync(() async {
        for (var i = 0; i < 5; i++) {
          await dio.get<dynamic>('https://api.example.com/orders/$i');
        }
      });
      await tester.pump();

      // Assert
      expect(_shownUrls(tester), [
        'https://api.example.com/orders/4',
        'https://api.example.com/orders/3',
        'https://api.example.com/orders/2',
      ]);
    });
  });

  group('GIVEN a request with a 200 KB JSON response body', () {
    final body = {
      'items': [
        for (var i = 0; i < 2000; i++)
          {'id': i, 'name': 'Product $i', 'price': i * 1.5},
      ],
    };

    Future<void> openDetail(WidgetTester tester) async {
      await tester.pumpWidget(MaterialApp(
        home: IacNetworkDetailScreen(networkData: _request(1, body: body)),
      ));
      // The body is formatted in another isolate.
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 500)));
      await tester.pump();
    }

    Iterable<String> bodyLines(WidgetTester tester) => tester
        .widgetList<Text>(find.byType(Text))
        .where((text) => text.style?.fontFamily == 'monospace')
        .map((text) => text.data ?? '');

    testWidgets(
        'WHEN its detail opens THEN the body is laid out line by line, only the visible lines',
        (tester) async {
      // Act
      await openDetail(tester);
      await tester.scrollUntilVisible(find.text('{'), 300,
          scrollable: find.byType(Scrollable).first);

      // Assert
      final lines = bodyLines(tester).toList();
      expect(lines.first, '{');
      expect(lines.length, lessThan(200));
    });

    testWidgets('WHEN Copy body is tapped THEN the whole JSON is copied',
        (tester) async {
      // Arrange
      String? copied;
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      await openDetail(tester);

      // Act
      await tester.scrollUntilVisible(find.byTooltip('Copy body'), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.tap(find.byTooltip('Copy body'));
      await tester.pump();

      // Assert
      expect(jsonDecode(copied!), body);
    });
  });
}
