# MetaMantle Release Readiness Checklist

This document defines the formal engineering quality gates required before tagging and releasing any version of the **MetaMantle** package.

---

## 1. Quality Gates & Verification Matrix

Every gate must be evaluated and verified against live execution evidence before release approval:

| Gate | Verification Command / Metric | Standard | Current Status |
| :--- | :--- | :--- | :--- |
| **1. Formatting** | `dart format --output=none --set-exit-if-changed .` | 0 files modified | :white_check_mark: PASS (174 files, 0 changed) |
| **2. Static Analysis (Core)** | `dart analyze packages/meta_mantle_core` | 0 issues | :white_check_mark: PASS |
| **3. Static Analysis (Flutter)** | `flutter analyze packages/meta_mantle_flutter` | 0 issues | :white_check_mark: PASS |
| **4. Static Analysis (Root & Examples)** | `flutter analyze .`, `flutter analyze example`, `dart analyze example/static_html_site` | 0 issues | :white_check_mark: PASS |
| **5. Pure-Dart Core Tests** | `dart test packages/meta_mantle_core/test/core_pure_dart_test.dart` | All tests pass | :white_check_mark: PASS (2/2) |
| **6. Root Unit & Integration Tests** | `flutter test` | All tests pass | :white_check_mark: PASS (461/461) |
| **7. Consumer Tests** | `cd example/static_html_site; dart test` | All tests pass | :white_check_mark: PASS (3/3) |
| **8. Package Dry-Run** | `dart pub publish --dry-run` (all 3 packages) | 0 errors | :white_check_mark: PASS (`meta_mantle_core`: 0 warnings, `meta_mantle_flutter`: 0 warnings) |
| **9. Flutter Web JS Build** | `flutter build web --release` in `example/` | Clean build in `build/web` | :white_check_mark: PASS |
| **10. Flutter Web Wasm Build** | `flutter build web --release --wasm` in `example/` | `main.dart.wasm` emitted | :white_check_mark: PASS |
| **11. Static CLI Builder (All 3 Strategies)** | `meta_mantle build-web --mode prerender --strict --release` | HTML, sitemap.xml, robots.txt | :white_check_mark: PASS (6 routes, 0 HTML errors) |
| **12. Security Audit** | Pinned Gitleaks `git` and `dir` scans with `--redact` | 0 unresolved findings in history and checkout files | Verified in GitHub Actions CI |

---

## 2. Detailed Verification Checklists

### A. Architectural Isolation
- [x] `lib/meta_mantle_core.dart` imports zero `package:flutter`, zero `dart:io`, and zero `package:web`.
- [x] `lib/meta_mantle_server.dart` imports zero `package:flutter` and zero `package:web`.
- [x] `lib/meta_mantle_universal.dart` provides clean multi-target rendering across browser DOM, server HTML, and Flutter widgets.
- [x] `MantleDomRenderer` uses `package:web` and `dart:js_interop` with conditional export (`dom_renderer_stub.dart`) for platform safety.
- [x] `lib/meta_mantle.dart` uses conditional imports for non-web platforms (`src/runtime/web_dom_stub.dart`).
- [x] Zero deprecated `dart:html` imports across the codebase.

### B. Security & Cryptographic Integrity
- [x] Crawler defaults to localhost denied, manually validates redirects, bounds response streaming, rejects downgrade/loops, and uses a direct pinned-address socket transport (no proxy or unchecked fallback). `RestDataProvider` and `GraphQLDataProvider` are protected by default via `ssrfGuard.createPinnedClient()`, pinning socket connections to pre-validated IP addresses to prevent DNS rebinding attacks. Custom caller-supplied HTTP clients can opt into the same protection via `SsrfGuard.createPinnedClient()`.
- [x] Chunk-by-chunk stream counting with immediate abort on oversized responses (`BytesBuilder`).
- [x] Incoming HTTP `Host` headers validated against registered tenants (`TenantHostValidator`).
- [x] Untrusted `x-tenant-id` request headers ignored when host validation is active.
- [x] Cryptographic SHA-256 ETags used on server SSR responses.
- [x] Unicode character escaping for `<script type="application/ld+json">` against XSS breakout.
- [x] HTML attribute and text escaping verified in `HtmlSanitizer` and `MetadataRenderer`.

### C. HTTP & Caching Conformance
- [x] RFC 7232 §3.3 precedence: non-matching `If-None-Match` strictly ignores `If-Modified-Since`.
- [x] Weak ETag comparison (`W/"..."` vs `"..."` vs `*`).
- [x] `Last-Modified` and `Cache-Control` headers included on 304 Not Modified responses.
- [x] True access-order LRU cache eviction in `MemoryCacheStore`.
- [x] RFC 5861 `stale-while-revalidate` and `stale-if-error` origin recovery.
- [x] Single-flight coordination preventing cache stampedes with fail-closed timeout.

### D. Vertical Solution Verification
- [x] E-commerce 9-step inventory lifecycle verified (request -> cache -> price change -> event -> invalidate -> new render -> JSON-LD -> Merchant feed).
- [x] Faceted navigation crawl budget protection verified.
- [x] Pure Dart SVG social card generation verified.
- [x] Core Web Vitals telemetry ingestion and p75 CrUX classification verified.
- [ ] Cloudflare and Nginx adapters have live request paths; CloudFront remains unsupported until AWS authentication and API calls are implemented.
- [x] SEO regression test engine and CLI command verified.
- [ ] Jaspr support is a metadata/HTML compatibility bridge; no native Jaspr component or router adapter is provided.

### E. Documentation & Repository Health
- [x] Obsolete GitHub Pages deployment workflow (`pages.yml`) deleted.
- [x] Obsolete CNAME references removed.
- [x] CI workflow (`ci.yml`) hardened and decoupled from website deployment.
- [x] `.env.example` created with safe placeholder variables.
- [x] `.gitignore` hardened against private keys, certificates, and credentials.
- [x] All 32+ documentation guides reviewed and cross-referenced.
- [x] `CONTRIBUTING.md`, `SECURITY.md`, `SUPPORT.md`, `CODE_OF_CONDUCT.md`, `GOVERNANCE.md` created.
- [x] `API_STABILITY.md`, `INTEGRATION_CONTRACT.md`, and `RELEASE_READINESS.md` created.

---

## 3. Versioning Baseline Policy

- The package is currently at **v0.1.0** baseline.
- Version **1.0.0** will be declared after initial real-world production feedback from downstream consumers (including the standalone landing website) without breaking public API changes.

