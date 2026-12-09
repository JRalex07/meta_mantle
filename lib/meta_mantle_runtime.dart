/// Pure-Dart runtime coordinator and imperative metadata API for MetaMantle.
///
/// Browser DOM access is conditionally compiled via `dart.library.js_interop`
/// and becomes a no-op on non-web targets.
library;

export 'src/runtime/head_adapter_contract.dart';
export 'src/runtime/meta_mantle.dart';
export 'src/runtime/runtime_coordinator.dart';
