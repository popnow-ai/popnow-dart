import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:popnow/popnow.dart';
import 'package:test/test.dart';

void main() {
  group('PopNowClient', () {
    test('rejects empty apiKey', () {
      expect(
        () => PopNowClient(apiKey: '   '),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('listModels and getModel unwrap native envelope', () async {
      final mock = MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer sk-popnow-test');
        if (request.url.path == '/api/v1/models') {
          expect(request.url.queryParameters['modality'], 'text-to-image');
          return http.Response(
            jsonEncode(<String, Object?>{
              'code': 200,
              'msg': 'ok',
              'request_id': 'req-1',
              'data': <Object?>[
                <String, Object?>{
                  'id': 'alibaba/z-image-turbo/text-to-image',
                  'modality': 'text-to-image',
                  'provider': 'alibaba',
                },
              ],
            }),
            200,
          );
        }
        if (request.url.path ==
            '/api/v1/models/alibaba/z-image-turbo/text-to-image') {
          return http.Response(
            jsonEncode(<String, Object?>{
              'code': 200,
              'msg': 'ok',
              'request_id': 'req-2',
              'data': <String, Object?>{
                'id': 'alibaba/z-image-turbo/text-to-image',
                'name': 'Z-Image Turbo',
                'modality': 'text-to-image',
              },
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final client = PopNowClient(apiKey: 'sk-popnow-test', httpClient: mock);
      final models = await client.listModels(modality: 'text-to-image');
      expect(models, hasLength(1));
      expect(models.first.id, 'alibaba/z-image-turbo/text-to-image');

      final detail = await client.getModel(
        'alibaba/z-image-turbo/text-to-image',
      );
      expect(detail.name, 'Z-Image Turbo');
    });

    test('quoteJob, createTask with Idempotency-Key, and waitForTask',
        () async {
      var pollCount = 0;
      final mock = MockClient((request) async {
        if (request.url.path == '/api/v1/jobs/quote') {
          final body = jsonDecode(request.body) as Map<String, Object?>;
          expect(body['model'], 'kling/3.0/text-to-video');
          expect(body['maxChargeUsd'], '1.00');
          return http.Response(
            jsonEncode(<String, Object?>{
              'code': 200,
              'msg': 'ok',
              'request_id': 'req-quote',
              'data': <String, Object?>{
                'quoteId': 'q-123',
                'model': 'kling/3.0/text-to-video',
                'estimatedCostUsd': '0.4200',
                'maxChargeUsd': '1.00',
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/jobs/createTask') {
          expect(request.headers['Idempotency-Key'], 'idem-001');
          final body = jsonDecode(request.body) as Map<String, Object?>;
          expect(body['quoteId'], 'q-123');
          expect(body['expectedCostUsd'], '0.4200');
          expect(body['callBackUrl'], 'https://example.com/hook');
          return http.Response(
            jsonEncode(<String, Object?>{
              'code': 200,
              'msg': 'ok',
              'request_id': 'req-create',
              'data': <String, Object?>{
                'taskId': 'task-99',
                'state': 'pending',
                'estimatedCostUsd': '0.4200',
              },
            }),
            200,
          );
        }
        if (request.url.path == '/api/v1/jobs/recordInfo') {
          expect(request.url.queryParameters['taskId'], 'task-99');
          pollCount++;
          final state = pollCount < 2 ? 'running' : 'succeeded';
          return http.Response(
            jsonEncode(<String, Object?>{
              'code': 200,
              'msg': 'ok',
              'request_id': 'req-poll-$pollCount',
              'data': <String, Object?>{
                'taskId': 'task-99',
                'state': state,
                'costUsd': state == 'succeeded' ? '0.4200' : null,
                'output': state == 'succeeded'
                    ? <String, Object?>{
                        'url': 'https://cdn.popnow.ai/out.mp4',
                      }
                    : null,
              },
            }),
            200,
          );
        }
        return http.Response('not found', 404);
      });

      final client = PopNowClient(apiKey: 'sk-popnow-test', httpClient: mock);
      final quote = await client.quoteJob(
        model: 'kling/3.0/text-to-video',
        input: const <String, Object?>{'prompt': 'Ocean waves at dawn'},
        maxChargeUsd: '1.00',
      );
      expect(quote.quoteId, 'q-123');
      expect(quote.estimatedCostUsd, '0.4200');

      final created = await client.createTask(
        model: 'kling/3.0/text-to-video',
        input: const <String, Object?>{'prompt': 'Ocean waves at dawn'},
        quoteId: quote.quoteId,
        expectedCostUsd: quote.estimatedCostUsd,
        callbackUrl: 'https://example.com/hook',
        idempotencyKey: 'idem-001',
      );
      expect(created.taskId, 'task-99');
      expect(created.state, TaskState.pending);

      final record = await client.waitForTask(
        created.taskId,
        pollInterval: const Duration(milliseconds: 5),
        timeout: const Duration(seconds: 2),
      );
      expect(pollCount, 2);
      expect(record.state, TaskState.succeeded);
      expect(record.costUsd, '0.4200');
      expect(record.output?['url'], 'https://cdn.popnow.ai/out.mp4');
    });

    test('listJobs, retryJob, purgeJob, getUsage, and getDownloadUrl',
        () async {
      final mock = MockClient((request) async {
        switch (request.url.path) {
          case '/api/v1/jobs':
            return http.Response(
              jsonEncode(<String, Object?>{
                'code': 200,
                'msg': 'ok',
                'data': <String, Object?>{
                  'items': <Object?>[
                    <String, Object?>{'taskId': 't-1', 'state': 'succeeded'},
                  ],
                  'nextCursor': 'cur-2',
                },
              }),
              200,
            );
          case '/api/v1/jobs/retry':
            return http.Response(
              jsonEncode(<String, Object?>{
                'code': 200,
                'msg': 'ok',
                'data': <String, Object?>{'taskId': 't-2', 'state': 'pending'},
              }),
              200,
            );
          case '/api/v1/jobs/purge':
            return http.Response(
              jsonEncode(<String, Object?>{
                'code': 200,
                'msg': 'ok',
                'data': <String, Object?>{'purged': true},
              }),
              200,
            );
          case '/api/v1/usage':
            return http.Response(
              jsonEncode(<String, Object?>{
                'code': 200,
                'msg': 'ok',
                'data': <String, Object?>{
                  'totalCostUsd': '3.7500',
                  'balanceUsd': '46.2500',
                  'requestCount': 12,
                },
              }),
              200,
            );
          case '/api/v1/common/download-url':
            return http.Response(
              jsonEncode(<String, Object?>{
                'code': 200,
                'msg': 'ok',
                'data': <String, Object?>{
                  'url': 'https://cdn.popnow.ai/signed/asset.png',
                },
              }),
              200,
            );
        }
        return http.Response('not found', 404);
      });

      final client = PopNowClient(apiKey: 'sk-popnow-test', httpClient: mock);
      final page = await client.listJobs(limit: 10);
      expect(page.items, hasLength(1));
      expect(page.nextCursor, 'cur-2');

      final retried = await client.retryJob('t-1');
      expect(retried.taskId, 't-2');

      final purged = await client.purgeJob('t-1');
      expect(purged['purged'], isTrue);

      final usage = await client.getUsage();
      expect(usage.totalCostUsd, '3.7500');
      expect(usage.balanceUsd, '46.2500');
      expect(usage.requestCount, 12);

      final dl = await client.getDownloadUrl('https://cdn.popnow.ai/raw.png');
      expect(dl, 'https://cdn.popnow.ai/signed/asset.png');
    });

    test('chatCompletions calls /v1/chat/completions', () async {
      final mock = MockClient((request) async {
        expect(request.url.path, '/v1/chat/completions');
        final body = jsonDecode(request.body) as Map<String, Object?>;
        expect(body['model'], 'anthropic/claude-haiku-5.5/chat');
        return http.Response(
          jsonEncode(<String, Object?>{
            'id': 'chatcmpl-1',
            'model': 'anthropic/claude-haiku-5.5/chat',
            'choices': <Object?>[
              <String, Object?>{
                'index': 0,
                'message': <String, Object?>{
                  'role': 'assistant',
                  'content': 'Hello from PopNow!',
                },
                'finish_reason': 'stop',
              },
            ],
            'usage': <String, Object?>{
              'prompt_tokens': 10,
              'completion_tokens': 5,
              'total_tokens': 15,
            },
          }),
          200,
        );
      });

      final client = PopNowClient(apiKey: 'sk-popnow-test', httpClient: mock);
      final completion = await client.chatCompletions(
        model: 'anthropic/claude-haiku-5.5/chat',
        messages: const <ChatMessage>[
          ChatMessage(role: 'user', content: 'Say hello'),
        ],
      );
      expect(completion.firstContent, 'Hello from PopNow!');
      expect(completion.usage?.totalTokens, 15);
    });

    test('throws PopNowException on non-200 envelope code and HTTP errors',
        () async {
      final envelopeMock = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'code': 402,
            'msg': 'Insufficient USD API balance',
            'request_id': 'req-bal',
          }),
          200,
        );
      });
      final c1 = PopNowClient(
        apiKey: 'sk-popnow-test',
        httpClient: envelopeMock,
      );
      await expectLater(
        c1.getUsage(),
        throwsA(
          isA<PopNowException>()
              .having((e) => e.code, 'code', 402)
              .having((e) => e.requestId, 'requestId', 'req-bal'),
        ),
      );

      final httpMock = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'error': <String, Object?>{'message': 'Invalid API key'},
          }),
          401,
        );
      });
      final c2 = PopNowClient(apiKey: 'sk-popnow-bad', httpClient: httpMock);
      await expectLater(
        c2.chatCompletions(
          model: 'anthropic/claude-haiku-5.5/chat',
          messages: const <ChatMessage>[
            ChatMessage(role: 'user', content: 'hi'),
          ],
        ),
        throwsA(
          isA<PopNowException>().having((e) => e.statusCode, 'statusCode', 401),
        ),
      );
    });

    test('waitForTask throws PopNowTimeoutException when timeout expires',
        () async {
      final mock = MockClient((request) async {
        return http.Response(
          jsonEncode(<String, Object?>{
            'code': 200,
            'msg': 'ok',
            'data': <String, Object?>{'taskId': 't-slow', 'state': 'running'},
          }),
          200,
        );
      });
      final client = PopNowClient(apiKey: 'sk-popnow-test', httpClient: mock);
      await expectLater(
        client.waitForTask(
          't-slow',
          pollInterval: const Duration(milliseconds: 10),
          timeout: const Duration(milliseconds: 15),
        ),
        throwsA(
          isA<PopNowTimeoutException>().having(
            (e) => e.taskId,
            'taskId',
            't-slow',
          ),
        ),
      );
    });
  });
}
