# Changelog

## 0.4.0

- Extracted `meta_mantle_core` as an independent pure-Dart package with zero Flutter SDK dependency.
- Hardened `MemoryCacheStore` (`maxEntries > 0` validation), `SingleFlightCoordinator` (configurable lock retry/TTL and safe release), `ServerResponse` (CRLF & HTML-escape hardening), cache key canonicalization, and `MantleStateRegistry` (`const` unkeyed component isolation and key type-change safety).
