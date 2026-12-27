# Changelog

## 0.1.0

- Initial release of the pure Dart 3 PopNow SDK (`popnow`) supporting Android, iOS, Linux, macOS, Web, and Windows.
- Added `PopNowClient` for native PopNow API endpoints: `/api/v1/models`, `/api/v1/jobs/quote`, `/api/v1/jobs/createTask` (with `Idempotency-Key`), `/api/v1/jobs/recordInfo`, `waitForTask`, `/api/v1/jobs`, `/api/v1/jobs/retry`, `/api/v1/jobs/purge`, `/api/v1/usage`, and `/api/v1/common/download-url`.
- Added OpenAI-compatible `/v1/chat/completions` support.
- Added typed response models with exact decimal USD string amounts and typed `PopNowException` / `PopNowTimeoutException` errors.
