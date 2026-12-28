# Changelog

## 1.3.0

### Behaviour changes

- The path sent by the client is always forwarded relative to the configured endpoint.
- Requests with a `..` path segment get HTTP 400. This includes a trailing `/..` and segments
  that come from route captures. `/../` previously raised an unhandled exception.
- Extra leading slashes in the forwarded path are collapsed (`//admin` is forwarded as `admin`).
- A full URL in a route `path:` is no longer honoured. Use the route `endpoint:` option to send
  a route to another host.
- A route `endpoint:` and `path:` are always joined with exactly one slash.
- A route `endpoint:` with a leading slash (`'/v2'`) resolves from the host root instead of
  below the proxy's endpoint path.
- Custom request classes that call `super` in `path` now receive a value starting with `./`.
