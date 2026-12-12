import 'package:auto_route/auto_route.dart';
import 'package:lume/core/remote_config/remote_config.dart';

/// Keeps the Lume Merge route unreachable while `lume_merge_enabled` is off.
///
/// Reads the flag on every navigation so a console change applies on the next
/// fetch. Blocks silently: entry points are hidden separately, so a blocked
/// navigation only happens through a stale link.
class MergeGuard extends AutoRouteGuard {
  MergeGuard(this._remoteConfig);

  final IRemoteConfig _remoteConfig;

  /// Whether the Merge route may open for the given flag value.
  static bool allows({required bool flagEnabled}) => flagEnabled;

  @override
  void onNavigation(NavigationResolver resolver, StackRouter router) {
    if (allows(flagEnabled: _remoteConfig.lumeMergeEnabled)) {
      resolver.next();
      return;
    }
    resolver.next(false);
  }
}
