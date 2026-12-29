# Security Policy

## Reporting a Vulnerability

Please do **not** open a public GitHub issue for security vulnerabilities.

- Open a [private security advisory](https://github.com/popnow-ai/popnow-dart/security/advisories/new) on GitHub, or
- Email **support@popnow.ai** with `Security` in the subject line.

Include the affected package version, a clear description of the issue, and reproduction steps. Never include a live `POPNOW_API_KEY`; if a key may have been exposed, revoke it immediately in the [PopNow API console](https://popnow.ai/api/console/keys).

## Supported Versions

Security updates are released for the latest minor version of `popnow`.

## Handling Secrets

- Never hardcode `POPNOW_API_KEY` in mobile or web client bundles shipped to end users; proxy requests through your backend when running in untrusted environments.
- Do not log `Authorization` headers or presigned asset URLs returned by the PopNow API.
- Use an HTTPS base URL without credentials, a query or a fragment. HTTP is reserved for local loopback testing. Authenticated requests do not follow redirects.
