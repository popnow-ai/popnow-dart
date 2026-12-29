import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:popnow/popnow.dart';
import 'package:test/test.dart';

void main() {
  const key = 'fixture-client-key';

  test('normalizes a proxy path and sends the trimmed key only as a header',
      () async {
    final client = PopNowClient(
      apiKey: '  $key  ',
      baseUrl: ' https://example.test/proxy/// ',
      httpClient: MockClient((request) async {
        expect(request.url.path, '/proxy/api/v1/models');
        expect(request.url.queryParameters, {'provider': 'A+B & C'});
        expect(request.url.toString(), isNot(contains(key)));
        expect(request.headers['Authorization'], 'Bearer $key');
        expect(request.followRedirects, isFalse);
        return http.Response('{"code":200,"data":[]}', 200);
      }),
    );
    expect(await client.listModels(provider: 'A+B & C'), isEmpty);
  });

  test('invalid origins and keys fail without including the supplied value',
      () {
    final safeError = throwsA(isA<ArgumentError>()
        .having((e) => e.toString(), 'error', isNot(contains(key))));
    for (final url in [
      '/relative',
      'http://example.test',
      'http://127.example.test',
      'https://user:$key@example.test',
      'https://example.test?key=$key',
      'https://example.test/#$key',
    ]) {
      expect(() => PopNowClient(apiKey: key, baseUrl: url), safeError);
    }
    expect(() => PopNowClient(apiKey: '$key\r\ninvalid'), safeError);
    expect(() => PopNowClient(apiKey: key, timeout: Duration.zero), safeError);
  });

  for (final status in [200, 401]) {
    test('redacts message and tracing ID on a rejection with HTTP $status',
        () async {
      final client = PopNowClient(
        apiKey: key,
        httpClient: MockClient((_) async {
          const message = 'Bearer $key rejected: $key';
          return http.Response(
            jsonEncode({
              'code': 401,
              'request_id': 'req-$key',
              if (status == 200)
                'msg': message
              else
                'error': {'message': message},
            }),
            status,
          );
        }),
      );
      await expectLater(
        client.getUsage(),
        throwsA(isA<PopNowException>()
            .having((e) => e.statusCode, 'status', status == 200 ? null : 401)
            .having((e) => e.code, 'code', 401)
            .having((e) => e.message, 'message', contains('rejected'))
            .having((e) => e.requestId, 'trace', startsWith('req-'))
            .having((e) => e.toString(), 'log', isNot(contains(key)))),
      );
    });
  }

  test('a gateway failure does not retry task submission or expose raw text',
      () async {
    var attempts = 0;
    final client = PopNowClient(
      apiKey: key,
      httpClient: MockClient((request) async {
        attempts++;
        return http.Response(
            'rejected ${request.headers["Authorization"]}', 503);
      }),
    );
    await expectLater(
      client.createTask(model: 'test', input: {}),
      throwsA(isA<PopNowException>()
          .having((e) => e.statusCode, 'status', 503)
          .having((e) => e.toString(), 'log', isNot(contains(key)))),
    );
    expect(attempts, 1);
  });

  test('a redirect is an error even if the body contains a success envelope',
      () async {
    final client = PopNowClient(
      apiKey: key,
      baseUrl: 'http://127.0.0.1:8080/',
      httpClient: MockClient((_) async => http.Response(
            '{"code":200,"data":[],"request_id":42}',
            307,
          )),
    );
    await expectLater(
        client.listModels(),
        throwsA(
            isA<PopNowException>().having((e) => e.statusCode, 'status', 307)));
  });

  test('transport exceptions cannot include the key in a message or URI',
      () async {
    final client = PopNowClient(
      apiKey: key,
      httpClient: MockClient((_) async {
        throw http.ClientException(
            'failure $key', Uri.https('example.test', key));
      }),
    );
    await expectLater(
        client.listModels(),
        throwsA(isA<http.ClientException>()
            .having((e) => e.toString(), 'log', isNot(contains(key)))));
  });

  test('stalled response bodies time out after a single attempt', () async {
    final stream = StreamController<List<int>>();
    var attempts = 0;
    final client = PopNowClient(
      apiKey: key,
      timeout: const Duration(milliseconds: 15),
      httpClient: MockClient.streaming((request, body) async {
        attempts++;
        return http.StreamedResponse(stream.stream, 200);
      }),
    );
    await expectLater(client.getUsage(), throwsA(isA<TimeoutException>()));
    await stream.close();
    expect(attempts, 1);
  });

  test('polling deadline covers an in-flight request without resubmission',
      () async {
    final pending = Completer<http.Response>();
    var attempts = 0;
    final client = PopNowClient(
      apiKey: key,
      httpClient: MockClient((_) {
        attempts++;
        return pending.future;
      }),
    );
    await expectLater(
      client.waitForTask('task-id', timeout: const Duration(milliseconds: 20)),
      throwsA(isA<PopNowTimeoutException>()
          .having((e) => e.taskId, 'task ID', 'task-id')),
    );
    pending.complete(
        http.Response('{"code":200,"data":{"state":"running"}}', 200));
    expect(attempts, 1);
  });
}
