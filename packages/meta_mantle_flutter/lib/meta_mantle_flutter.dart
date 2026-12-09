/// Flutter Widget rendering and runtime extensions for MetaMantle.
///
/// Import this entrypoint in Flutter applications targeting mobile, desktop,
/// or Flutter Web CanvasKit/Skwasm where Flutter widget trees are rendered.
library;

export 'package:meta_mantle_core/meta_mantle_universal.dart';

export 'src/integrations/meta_mantle_go_router_observer.dart';
export 'src/integrations/meta_mantle_navigator_observer.dart';
export 'src/runtime/meta_head.dart';
export 'src/universal/rendering/flutter_renderer.dart';
export 'src/universal/runtime/run_mantle_app.dart';
