/// Lifecycle states reported by `/api/v1/jobs/recordInfo`.
enum TaskState {
  /// Task is queued and waiting to start.
  pending('pending'),

  /// Task is currently running.
  running('running'),

  /// Task completed successfully.
  succeeded('succeeded'),

  /// Task failed (charges are refunded automatically to your USD API balance).
  failed('failed'),

  /// Task expired before completion.
  expired('expired'),

  /// Unrecognized future state returned by the API.
  unknown('unknown');

  const TaskState(this.value);

  /// Wire string value returned by the PopNow API.
  final String value;

  /// Whether this state is terminal and polling should stop.
  bool get isTerminal =>
      this == TaskState.succeeded ||
      this == TaskState.failed ||
      this == TaskState.expired;

  /// Parses an API state string into a [TaskState].
  static TaskState fromString(String? raw) {
    switch (raw) {
      case 'pending':
        return TaskState.pending;
      case 'running':
        return TaskState.running;
      case 'succeeded':
        return TaskState.succeeded;
      case 'failed':
        return TaskState.failed;
      case 'expired':
        return TaskState.expired;
      default:
        return TaskState.unknown;
    }
  }
}

/// Model catalog entry returned by `/api/v1/models`.
class PopNowModel {
  /// Creates a [PopNowModel].
  const PopNowModel({
    required this.id,
    this.name,
    this.modality,
    this.provider,
    this.description,
    this.pricing,
    required this.raw,
  });

  /// Parses a [PopNowModel] from a JSON object.
  factory PopNowModel.fromJson(Map<String, Object?> json) {
    final pricingRaw = json['pricing'];
    return PopNowModel(
      id: (json['id'] ?? json['model'] ?? '').toString(),
      name: json['name'] as String?,
      modality: json['modality'] as String?,
      provider: json['provider'] as String?,
      description: json['description'] as String?,
      pricing:
          pricingRaw is Map ? Map<String, Object?>.from(pricingRaw) : null,
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Canonical model identifier (for example `kling/3.0/text-to-video`).
  final String id;

  /// Display name if provided.
  final String? name;

  /// Modality (for example `text-to-image`, `text-to-video`, `chat`).
  final String? modality;

  /// Upstream model provider name if provided.
  final String? provider;

  /// Short model summary if provided.
  final String? description;

  /// Pricing metadata map if provided.
  final Map<String, Object?>? pricing;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;
}

/// Exact USD price quote returned by `POST /api/v1/jobs/quote`.
class JobQuote {
  /// Creates a [JobQuote].
  const JobQuote({
    this.quoteId,
    this.model,
    this.estimatedCostUsd,
    this.maxChargeUsd,
    this.expiresAt,
    required this.raw,
  });

  /// Parses a [JobQuote] from a JSON object.
  factory JobQuote.fromJson(Map<String, Object?> json) {
    return JobQuote(
      quoteId: json['quoteId'] as String?,
      model: json['model'] as String?,
      estimatedCostUsd: json['estimatedCostUsd']?.toString(),
      maxChargeUsd: json['maxChargeUsd']?.toString(),
      expiresAt: json['expiresAt'] as String?,
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Quote identifier that can be passed to `createTask`.
  final String? quoteId;

  /// Quoted model identifier.
  final String? model;

  /// Exact decimal USD string estimated for this job.
  final String? estimatedCostUsd;

  /// Exact decimal USD maximum charge cap, if specified.
  final String? maxChargeUsd;

  /// ISO-8601 expiration timestamp of the quote, if provided.
  final String? expiresAt;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;
}

/// Response returned by `POST /api/v1/jobs/createTask` and `retryJob`.
class TaskCreated {
  /// Creates a [TaskCreated].
  const TaskCreated({
    required this.taskId,
    this.state,
    this.estimatedCostUsd,
    this.maxChargeUsd,
    required this.raw,
  });

  /// Parses a [TaskCreated] from a JSON object.
  factory TaskCreated.fromJson(Map<String, Object?> json) {
    final stateRaw = json['state'] as String?;
    return TaskCreated(
      taskId: (json['taskId'] ?? json['id'] ?? '').toString(),
      state: stateRaw != null ? TaskState.fromString(stateRaw) : null,
      estimatedCostUsd: json['estimatedCostUsd']?.toString(),
      maxChargeUsd: json['maxChargeUsd']?.toString(),
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Created task identifier.
  final String taskId;

  /// Initial task state if returned.
  final TaskState? state;

  /// Exact decimal USD string estimated for the job.
  final String? estimatedCostUsd;

  /// Exact decimal USD maximum charge cap if present.
  final String? maxChargeUsd;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;
}

/// Task status and output record returned by `GET /api/v1/jobs/recordInfo`.
class TaskRecord {
  /// Creates a [TaskRecord].
  const TaskRecord({
    required this.taskId,
    required this.state,
    this.model,
    this.costUsd,
    this.estimatedCostUsd,
    this.maxChargeUsd,
    this.output,
    this.error,
    required this.raw,
  });

  /// Parses a [TaskRecord] from a JSON object.
  factory TaskRecord.fromJson(Map<String, Object?> json) {
    final outputRaw = json['output'];
    return TaskRecord(
      taskId: (json['taskId'] ?? json['id'] ?? '').toString(),
      state: TaskState.fromString(json['state'] as String?),
      model: json['model'] as String?,
      costUsd: json['costUsd']?.toString(),
      estimatedCostUsd: json['estimatedCostUsd']?.toString(),
      maxChargeUsd: json['maxChargeUsd']?.toString(),
      output: outputRaw is Map ? Map<String, Object?>.from(outputRaw) : null,
      error: json['error']?.toString(),
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Unique task identifier.
  final String taskId;

  /// Current lifecycle state.
  final TaskState state;

  /// Model identifier used by this task.
  final String? model;

  /// Exact decimal USD string billed once settled.
  final String? costUsd;

  /// Exact decimal USD string originally estimated.
  final String? estimatedCostUsd;

  /// Exact decimal USD maximum charge cap if set.
  final String? maxChargeUsd;

  /// Output payload map once the task succeeds.
  final Map<String, Object?>? output;

  /// Error message if the task failed.
  final String? error;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;
}

/// Paginated job list returned by `GET /api/v1/jobs`.
class JobListPage {
  /// Creates a [JobListPage].
  const JobListPage({
    required this.items,
    this.nextCursor,
    required this.raw,
  });

  /// Parses a [JobListPage] from a JSON object.
  factory JobListPage.fromJson(Map<String, Object?> json) {
    final listRaw = json['items'] ?? json['jobs'] ?? const <Object?>[];
    final parsed = <TaskRecord>[];
    if (listRaw is List) {
      for (final entry in listRaw) {
        if (entry is Map) {
          parsed.add(TaskRecord.fromJson(Map<String, Object?>.from(entry)));
        }
      }
    }
    return JobListPage(
      items: List<TaskRecord>.unmodifiable(parsed),
      nextCursor: json['nextCursor'] as String?,
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Task records on this page.
  final List<TaskRecord> items;

  /// Pagination cursor for the next page, if any.
  final String? nextCursor;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;
}

/// USD API usage summary returned by `GET /api/v1/usage`.
class UsageSummary {
  /// Creates a [UsageSummary].
  const UsageSummary({
    this.totalCostUsd,
    this.balanceUsd,
    this.requestCount,
    required this.raw,
  });

  /// Parses a [UsageSummary] from a JSON object.
  factory UsageSummary.fromJson(Map<String, Object?> json) {
    final reqCount = json['requestCount'] ?? json['requests'];
    return UsageSummary(
      totalCostUsd: json['totalCostUsd']?.toString(),
      balanceUsd: json['balanceUsd']?.toString(),
      requestCount: reqCount is num ? reqCount.toInt() : null,
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Exact decimal USD total spent in the requested period.
  final String? totalCostUsd;

  /// Remaining USD API balance if returned.
  final String? balanceUsd;

  /// Number of billed requests in the period.
  final int? requestCount;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;
}

/// Message in an OpenAI-compatible `/v1/chat/completions` request or response.
class ChatMessage {
  /// Creates a [ChatMessage].
  const ChatMessage({required this.role, required this.content});

  /// Parses a [ChatMessage] from a JSON object.
  factory ChatMessage.fromJson(Map<String, Object?> json) {
    return ChatMessage(
      role: (json['role'] ?? '').toString(),
      content: (json['content'] ?? '').toString(),
    );
  }

  /// Role (`system`, `user`, `assistant`, or `tool`).
  final String role;

  /// Text content of the message.
  final String content;

  /// Serializes this message to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
        'role': role,
        'content': content,
      };
}

/// Single choice in a [ChatCompletion] response.
class ChatChoice {
  /// Creates a [ChatChoice].
  const ChatChoice({
    required this.index,
    required this.message,
    this.finishReason,
  });

  /// Parses a [ChatChoice] from a JSON object.
  factory ChatChoice.fromJson(Map<String, Object?> json) {
    final msgRaw = json['message'];
    final msgMap = msgRaw is Map
        ? Map<String, Object?>.from(msgRaw)
        : const <String, Object?>{};
    final idx = json['index'];
    return ChatChoice(
      index: idx is num ? idx.toInt() : 0,
      message: ChatMessage.fromJson(msgMap),
      finishReason: json['finish_reason'] as String?,
    );
  }

  /// Zero-based index of this choice.
  final int index;

  /// Assistant message produced for this choice.
  final ChatMessage message;

  /// Reason generation stopped (for example `stop` or `length`).
  final String? finishReason;
}

/// Token usage reported by `/v1/chat/completions`.
class ChatUsage {
  /// Creates a [ChatUsage].
  const ChatUsage({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
  });

  /// Parses a [ChatUsage] from a JSON object.
  factory ChatUsage.fromJson(Map<String, Object?> json) {
    final p = json['prompt_tokens'];
    final c = json['completion_tokens'];
    final t = json['total_tokens'];
    return ChatUsage(
      promptTokens: p is num ? p.toInt() : null,
      completionTokens: c is num ? c.toInt() : null,
      totalTokens: t is num ? t.toInt() : null,
    );
  }

  /// Input prompt tokens.
  final int? promptTokens;

  /// Generated completion tokens.
  final int? completionTokens;

  /// Combined prompt and completion tokens.
  final int? totalTokens;
}

/// Response returned by `POST /v1/chat/completions`.
class ChatCompletion {
  /// Creates a [ChatCompletion].
  const ChatCompletion({
    required this.id,
    required this.model,
    required this.choices,
    this.usage,
    required this.raw,
  });

  /// Parses a [ChatCompletion] from a JSON object.
  factory ChatCompletion.fromJson(Map<String, Object?> json) {
    final choicesRaw = json['choices'];
    final parsedChoices = <ChatChoice>[];
    if (choicesRaw is List) {
      for (final item in choicesRaw) {
        if (item is Map) {
          parsedChoices.add(
            ChatChoice.fromJson(Map<String, Object?>.from(item)),
          );
        }
      }
    }
    final usageRaw = json['usage'];
    return ChatCompletion(
      id: (json['id'] ?? '').toString(),
      model: (json['model'] ?? '').toString(),
      choices: List<ChatChoice>.unmodifiable(parsedChoices),
      usage: usageRaw is Map
          ? ChatUsage.fromJson(Map<String, Object?>.from(usageRaw))
          : null,
      raw: Map<String, Object?>.unmodifiable(json),
    );
  }

  /// Completion identifier.
  final String id;

  /// Model identifier that handled the completion.
  final String model;

  /// Completion choices returned by the API.
  final List<ChatChoice> choices;

  /// Token usage breakdown if provided.
  final ChatUsage? usage;

  /// Full unparsed JSON payload.
  final Map<String, Object?> raw;

  /// Convenience getter returning the first choice's message content, if any.
  String? get firstContent =>
      choices.isEmpty ? null : choices.first.message.content;
}
