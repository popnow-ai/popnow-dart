import 'package:popnow/popnow.dart';

/// Run with:
/// `dart run -DPOPNOW_API_KEY=sk-popnow-... example/example.dart`
Future<void> main() async {
  const apiKey = String.fromEnvironment('POPNOW_API_KEY');
  if (apiKey.isEmpty) {
    throw StateError(
      'Pass -DPOPNOW_API_KEY=sk-popnow-... when running this example.',
    );
  }

  final client = PopNowClient(apiKey: apiKey);
  try {
    final quote = await client.quoteJob(
      model: 'alibaba/z-image-turbo/text-to-image',
      input: const <String, Object?>{
        'prompt': 'Minimalist architectural courtyard at golden hour',
      },
    );
    print('Quote ${quote.quoteId}: \$${quote.estimatedCostUsd}');

    final task = await client.createTask(
      model: 'alibaba/z-image-turbo/text-to-image',
      input: const <String, Object?>{
        'prompt': 'Minimalist architectural courtyard at golden hour',
      },
      quoteId: quote.quoteId,
      expectedCostUsd: quote.estimatedCostUsd,
    );
    final record = await client.waitForTask(task.taskId);
    print('Task ${record.taskId} finished: ${record.state.value}');
  } finally {
    client.close();
  }
}
