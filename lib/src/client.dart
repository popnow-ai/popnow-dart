import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'exceptions.dart';
import 'models.dart';

/// Pure Dart 3 client for the PopNow API (`https://api.popnow.ai`).
///
/// Works on Android, iOS, Linux, macOS, Web, and Windows without `dart:io`.
class PopNowClient {
  /// Creates a [PopNowClient] authenticated with a PopNow API key.
  PopNowClient({
    required String apiKey,
    String baseUrl = 'https://api.popnow.ai',
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 60),
  })  : _apiKey = _validateKey(apiKey),
        _baseUrl = _normalizeBaseUrl(baseUrl),
        _httpClient = httpClient ?? http.Client(),
        _ownsClient = httpClient == null {
    if (timeout <= Duration.zero) {
      throw ArgumentError('timeout must be positive');
    }
  }

  final String _apiKey;
  final String _baseUrl;
  final http.Client _httpClient;
  final bool _ownsClient;

  /// Default timeout for each individual HTTP request.
  final Duration timeout;

  /// Lists available models from `GET /api/v1/models`.
  Future<List<PopNowModel>> listModels({
    String? modality,
    String? provider,
  }) async {
    final query = <String, String>{};
    if (modality != null && modality.isNotEmpty) {
      query['modality'] = modality;
    }
    if (provider != null && provider.isNotEmpty) {
      query['provider'] = provider;
    }
    final data = await _requestNative(
      'GET',
      '/api/v1/models',
      queryParameters: query.isEmpty ? null : query,
    );
    if (data is List) {
      return _parseModelList(data);
    }
    if (data is Map) {
      final map = Map<String, Object?>.from(data);
      final list = map['models'] ?? map['items'] ?? map['data'];
      if (list is List) {
        return _parseModelList(list);
      }
    }
    return const <PopNowModel>[];
  }

  /// Fetches metadata for a single model from `GET /api/v1/models/{model}`.
  Future<PopNowModel> getModel(String model) async {
    final cleanModel = model.startsWith('/') ? model.substring(1) : model;
    final data = await _requestNative('GET', '/api/v1/models/$cleanModel');
    if (data is Map) {
      return PopNowModel.fromJson(Map<String, Object?>.from(data));
    }
    throw const PopNowException('Unexpected response payload for getModel');
  }

  /// Requests an exact USD cost quote via `POST /api/v1/jobs/quote`.
  Future<JobQuote> quoteJob({
    required String model,
    required Map<String, Object?> input,
    String? maxChargeUsd,
  }) async {
    final body = <String, Object?>{
      'model': model,
      'input': input,
      if (maxChargeUsd != null) 'maxChargeUsd': maxChargeUsd,
    };
    final data = await _requestNative('POST', '/api/v1/jobs/quote', body: body);
    if (data is Map) {
      return JobQuote.fromJson(Map<String, Object?>.from(data));
    }
    throw const PopNowException('Unexpected response payload for quoteJob');
  }

  /// Submits an asynchronous generation task via `POST /api/v1/jobs/createTask`.
  Future<TaskCreated> createTask({
    required String model,
    required Map<String, Object?> input,
    String? quoteId,
    String? expectedCostUsd,
    String? callbackUrl,
    String? idempotencyKey,
  }) async {
    final body = <String, Object?>{
      'model': model,
      'input': input,
      if (quoteId != null) 'quoteId': quoteId,
      if (expectedCostUsd != null) 'expectedCostUsd': expectedCostUsd,
      if (callbackUrl != null) 'callBackUrl': callbackUrl,
    };
    final headers = <String, String>{
      if (idempotencyKey != null && idempotencyKey.isNotEmpty)
        'Idempotency-Key': idempotencyKey,
    };
    final data = await _requestNative(
      'POST',
      '/api/v1/jobs/createTask',
      body: body,
      extraHeaders: headers.isEmpty ? null : headers,
    );
    if (data is Map) {
      return TaskCreated.fromJson(Map<String, Object?>.from(data));
    }
    throw const PopNowException('Unexpected response payload for createTask');
  }

  /// Retrieves a task record via `GET /api/v1/jobs/recordInfo?taskId=...`.
  Future<TaskRecord> getTask(String taskId) async {
    final data = await _requestNative(
      'GET',
      '/api/v1/jobs/recordInfo',
      queryParameters: <String, String>{'taskId': taskId},
    );
    if (data is Map) {
      return TaskRecord.fromJson(Map<String, Object?>.from(data));
    }
    throw const PopNowException('Unexpected response payload for getTask');
  }

  /// Polls [getTask] until the task reaches a terminal state
  /// (`succeeded`, `failed`, or `expired`).
  ///
  /// Throws [PopNowTimeoutException] if [timeout] elapses first.
  Future<TaskRecord> waitForTask(
    String taskId, {
    Duration pollInterval = const Duration(seconds: 2),
    Duration timeout = const Duration(minutes: 10),
  }) async {
    final stopwatch = Stopwatch()..start();
    final safeTaskId = _redact(taskId);
    var lastState = 'unknown';
    Never timedOut() => throw PopNowTimeoutException(
          'Timed out waiting for task $safeTaskId (last state: $lastState)',
          taskId: safeTaskId,
        );
    while (true) {
      final budget = timeout - stopwatch.elapsed;
      if (budget <= Duration.zero) timedOut();
      final record = await getTask(taskId).timeout(budget, onTimeout: timedOut);
      if (record.state.isTerminal) {
        return record;
      }
      lastState = record.state.value;
      final remaining = timeout - stopwatch.elapsed;
      if (remaining <= Duration.zero) timedOut();
      final delay = pollInterval < remaining ? pollInterval : remaining;
      await Future<void>.delayed(delay);
    }
  }

  /// Lists jobs via `GET /api/v1/jobs`.
  Future<JobListPage> listJobs({
    int? limit,
    String? cursor,
    String? state,
  }) async {
    final query = <String, String>{
      if (limit != null) 'limit': '$limit',
      if (cursor != null && cursor.isNotEmpty) 'cursor': cursor,
      if (state != null && state.isNotEmpty) 'state': state,
    };
    final data = await _requestNative(
      'GET',
      '/api/v1/jobs',
      queryParameters: query.isEmpty ? null : query,
    );
    if (data is Map) {
      return JobListPage.fromJson(Map<String, Object?>.from(data));
    }
    if (data is List) {
      return JobListPage.fromJson(<String, Object?>{'items': data});
    }
    throw const PopNowException('Unexpected response payload for listJobs');
  }

  /// Retries a task via `POST /api/v1/jobs/retry`.
  Future<TaskCreated> retryJob(String taskId) async {
    final data = await _requestNative(
      'POST',
      '/api/v1/jobs/retry',
      body: <String, Object?>{'taskId': taskId},
    );
    if (data is Map) {
      return TaskCreated.fromJson(Map<String, Object?>.from(data));
    }
    throw const PopNowException('Unexpected response payload for retryJob');
  }

  /// Purges task outputs via `POST /api/v1/jobs/purge`.
  Future<Map<String, Object?>> purgeJob(String taskId) async {
    final data = await _requestNative(
      'POST',
      '/api/v1/jobs/purge',
      body: <String, Object?>{'taskId': taskId},
    );
    if (data is Map) {
      return Map<String, Object?>.from(data);
    }
    return const <String, Object?>{};
  }

  /// Fetches USD API usage via `GET /api/v1/usage`.
  Future<UsageSummary> getUsage({String? from, String? to}) async {
    final query = <String, String>{
      if (from != null && from.isNotEmpty) 'from': from,
      if (to != null && to.isNotEmpty) 'to': to,
    };
    final data = await _requestNative(
      'GET',
      '/api/v1/usage',
      queryParameters: query.isEmpty ? null : query,
    );
    if (data is Map) {
      return UsageSummary.fromJson(Map<String, Object?>.from(data));
    }
    throw const PopNowException('Unexpected response payload for getUsage');
  }

  /// Resolves a temporary download URL via `POST /api/v1/common/download-url`.
  Future<String> getDownloadUrl(String assetUrl) async {
    final data = await _requestNative(
      'POST',
      '/api/v1/common/download-url',
      body: <String, Object?>{'url': assetUrl},
    );
    if (data is String) {
      return data;
    }
    if (data is Map) {
      final resolved = data['url'] ?? data['downloadUrl'];
      if (resolved is String) {
        return resolved;
      }
    }
    throw const PopNowException(
      'Unexpected response payload for getDownloadUrl',
    );
  }

  /// Creates an OpenAI-compatible chat completion via
  /// `POST /v1/chat/completions`.
  Future<ChatCompletion> chatCompletions({
    required String model,
    required List<ChatMessage> messages,
    double? temperature,
    int? maxTokens,
    Map<String, Object?>? extra,
  }) async {
    final body = <String, Object?>{
      if (extra != null) ...extra,
      'model': model,
      'messages': messages.map((m) => m.toJson()).toList(),
      if (temperature != null) 'temperature': temperature,
      if (maxTokens != null) 'max_tokens': maxTokens,
    };
    final decoded = await _sendJson('POST', '/v1/chat/completions', body: body);
    if (decoded is Map) {
      return ChatCompletion.fromJson(Map<String, Object?>.from(decoded));
    }
    throw const PopNowException(
      'Unexpected response payload for chatCompletions',
    );
  }

  /// Closes the underlying HTTP client if it was created by this instance.
  void close() {
    if (_ownsClient) {
      _httpClient.close();
    }
  }

  Future<Object?> _requestNative(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Map<String, Object?>? body,
    Map<String, String>? extraHeaders,
  }) async {
    final decoded = await _sendJson(
      method,
      path,
      queryParameters: queryParameters,
      body: body,
      extraHeaders: extraHeaders,
    );
    if (decoded is! Map) {
      throw const PopNowException('Expected JSON object envelope from API');
    }
    final envelope = Map<String, Object?>.from(decoded);
    final codeRaw = envelope['code'];
    final code = codeRaw is num ? codeRaw.toInt() : null;
    if (code != null && code != 200) {
      final msg = (envelope['msg'] ?? 'PopNow API error').toString();
      throw PopNowException(
        _redact(msg),
        code: code,
        requestId: _requestId(envelope['request_id']),
      );
    }
    return envelope['data'];
  }

  Future<Object?> _sendJson(
    String method,
    String path, {
    Map<String, String>? queryParameters,
    Map<String, Object?>? body,
    Map<String, String>? extraHeaders,
  }) async {
    final uri = _buildUri(path, queryParameters);
    final headers = <String, String>{
      'Authorization': 'Bearer $_apiKey',
      'Accept': 'application/json',
      'User-Agent': 'popnow-dart/0.1.0',
      if (body != null) 'Content-Type': 'application/json',
      if (extraHeaders != null) ...extraHeaders,
    };

    final request = http.Request(method, uri)
      ..followRedirects = false
      ..headers.addAll(headers);
    if (body != null) {
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      // Headers and body share a single deadline.
      response = await _httpClient
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on TimeoutException {
      throw TimeoutException('PopNow request timed out', timeout);
    } on http.ClientException catch (error) {
      throw http.ClientException(_redact(error.message));
    } on Exception catch (error) {
      if (!error.toString().contains(_apiKey)) rethrow;
      throw const PopNowException('PopNow request failed');
    }
    final decoded = _tryDecodeJson(response.body);

    if (response.statusCode < 200 || response.statusCode >= 300) {
      String message = 'HTTP ${response.statusCode}';
      int? code;
      String? requestId;
      if (decoded is Map) {
        requestId = _requestId(decoded['request_id']);
        final rawCode = decoded['code'];
        if (rawCode is num) {
          code = rawCode.toInt();
        }
        final err = decoded['error'];
        if (err is Map && err['message'] != null) {
          message = err['message'].toString();
        } else if (decoded['msg'] != null) {
          message = decoded['msg'].toString();
        } else if (decoded['message'] != null) {
          message = decoded['message'].toString();
        }
      } else if (response.body.isNotEmpty) {
        message = response.body;
      }
      throw PopNowException(
        _redact(message),
        statusCode: response.statusCode,
        code: code,
        requestId: requestId,
      );
    }

    if (decoded == null && response.body.trim().isNotEmpty) {
      throw PopNowException(
        'Invalid JSON response from PopNow API',
        statusCode: response.statusCode,
      );
    }
    return decoded;
  }

  Uri _buildUri(String path, Map<String, String>? queryParameters) {
    final parsed = Uri.parse('$_baseUrl$path');
    if (queryParameters == null || queryParameters.isEmpty) {
      return parsed;
    }
    return parsed.replace(
      queryParameters: <String, String>{
        ...parsed.queryParameters,
        ...queryParameters,
      },
    );
  }

  static Object? _tryDecodeJson(String source) {
    if (source.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(source);
    } on FormatException {
      return null;
    }
  }

  static List<PopNowModel> _parseModelList(List<Object?> list) {
    final result = <PopNowModel>[];
    for (final entry in list) {
      if (entry is Map) {
        result.add(PopNowModel.fromJson(Map<String, Object?>.from(entry)));
      }
    }
    return List<PopNowModel>.unmodifiable(result);
  }

  String _redact(String value) => value.replaceAll(_apiKey, '[REDACTED]');

  String? _requestId(Object? value) => value is String ? _redact(value) : null;

  static String _validateKey(String value) {
    final key = value.trim();
    if (key.isEmpty || key.codeUnits.any((c) => c < 33 || c > 126)) {
      throw ArgumentError('A valid API key is required');
    }
    return key;
  }

  static String _normalizeBaseUrl(String value) {
    var result = value.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    final uri = Uri.tryParse(result);
    if (uri == null ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError('Invalid PopNow base URL');
    }
    const local = {'localhost', '127.0.0.1', '::1'};
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' && local.contains(uri.host))) {
      throw ArgumentError('Use HTTPS except for local loopback testing');
    }
    return result;
  }
}
