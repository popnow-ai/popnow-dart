/// Official pure Dart 3 client for the PopNow API.
///
/// Supports Android, iOS, Linux, macOS, Web, and Windows using `package:http`.
library;

export 'src/client.dart' show PopNowClient;
export 'src/exceptions.dart' show PopNowException, PopNowTimeoutException;
export 'src/models.dart'
    show
        ChatChoice,
        ChatCompletion,
        ChatMessage,
        ChatUsage,
        JobListPage,
        JobQuote,
        PopNowModel,
        TaskCreated,
        TaskRecord,
        TaskState,
        UsageSummary;
