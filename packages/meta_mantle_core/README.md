# meta_mantle_core

Pure-Dart core package for the **MetaMantle** SEO, metadata, universal component IR, static generation, and native SSR framework.

- **Zero Flutter SDK dependency**: Installable in pure-Dart servers, CLI tools, and microservices via `dart pub add meta_mantle_core`.
- **Entrypoints**:
  - `package:meta_mantle_core/meta_mantle_core.dart` — Platform-independent metadata models, JSON-LD builders, HTML5 document/node serialization, sanitization, and SEO policy engine.
  - `package:meta_mantle_core/meta_mantle_runtime.dart` — Runtime coordinator and imperative `MetaMantle` API (browser DOM updates via `package:web` / `dart:js_interop` with no-op stubs on non-web).
  - `package:meta_mantle_core/meta_mantle_universal.dart` — Portable `MantleComponent` / `MantleNode` IR, state management, routing, and `MantleServerRenderer`.
  - `package:meta_mantle_core/meta_mantle_server.dart` — `MetaMantleServerEngine`, Shelf adapter, LRU caching, `SingleFlightCoordinator`, `SsrfGuard`, and `TenantHostValidator`.
  - `package:meta_mantle_core/meta_mantle_builder.dart` — `StaticHeadBuilder`, `FlutterWebBuildEngine`, `SitemapGenerator`, and `HtmlValidator`.

See the [MetaMantle repository](https://github.com/JRalex07/meta_mantle) for full documentation.
