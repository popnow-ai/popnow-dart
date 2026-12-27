# popnow

Official pure Dart 3 SDK for the [PopNow API](https://popnow.ai) — generate AI video, images, music, speech, and chat from Android, iOS, Linux, macOS, Web, and Windows with direct pay-as-you-go USD API balance billing (failed tasks are refunded automatically).

## Installation

```bash
dart pub add popnow
```

Or add to your `pubspec.yaml`:

```yaml
dependencies:
  popnow: ^0.1.0
```

## Quick Start

```dart
import 'package:popnow/popnow.dart';

Future<void> main() async {
  final client = PopNowClient(apiKey: 'sk-popnow-...');
  try {
    final quote = await client.quoteJob(
      model: 'alibaba/z-image-turbo/text-to-image',
      input: {'prompt': 'A sunlit glass greenhouse in Kyoto, editorial photo'},
    );
    print('Estimated cost: \$${quote.estimatedCostUsd}');

    final created = await client.createTask(
      model: 'alibaba/z-image-turbo/text-to-image',
      input: {'prompt': 'A sunlit glass greenhouse in Kyoto, editorial photo'},
      quoteId: quote.quoteId,
      expectedCostUsd: quote.estimatedCostUsd,
      idempotencyKey: 'greenhouse-001',
    );

    final result = await client.waitForTask(created.taskId);
    print('State: ${result.state.value}, cost: \$${result.costUsd}');
    print('Output: ${result.output}');
  } finally {
    client.close();
  }
}
```

## Chat Completions

```dart
final completion = await client.chatCompletions(
  model: 'anthropic/claude-haiku-5.5/chat',
  messages: [
    const ChatMessage(role: 'user', content: 'Write a haiku about light.'),
  ],
);
print(completion.firstContent);
```

## Supported Endpoints

| Method | Endpoint |
| --- | --- |
| `listModels` | `GET /api/v1/models` |
| `getModel` | `GET /api/v1/models/{model}` |
| `quoteJob` | `POST /api/v1/jobs/quote` |
| `createTask` | `POST /api/v1/jobs/createTask` |
| `getTask` | `GET /api/v1/jobs/recordInfo` |
| `waitForTask` | Polls `getTask` until terminal state |
| `listJobs` | `GET /api/v1/jobs` |
| `retryJob` | `POST /api/v1/jobs/retry` |
| `purgeJob` | `POST /api/v1/jobs/purge` |
| `getUsage` | `GET /api/v1/usage` |
| `getDownloadUrl` | `POST /api/v1/common/download-url` |
| `chatCompletions` | `POST /v1/chat/completions` |

## Documentation

- API Docs: https://popnow.ai/docs
- Support: support@popnow.ai
- License: MIT (`PopNow AI, LLC`)
