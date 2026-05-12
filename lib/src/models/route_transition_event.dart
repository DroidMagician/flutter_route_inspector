import 'package:flutter/widgets.dart';

/// A single navigation event recorded by [RouteInspectorNavigatorObserver].
@immutable
class RouteTransitionEvent {
  const RouteTransitionEvent({
    required this.kind,
    required this.timestamp,
    required this.toRouteLabel,
    this.fromRouteLabel,
    this.isDuplicatePush = false,
    this.screenTimeMs,
    this.routeHashCode,
  });

  final RouteTransitionKind kind;
  final DateTime timestamp;
  final String? fromRouteLabel;
  final String toRouteLabel;
  final bool isDuplicatePush;

  /// Time spent on the route that was exited (pop/remove/replace), if known.
  final int? screenTimeMs;
  final int? routeHashCode;

  Map<String, Object?> toJson() => {
        'kind': kind.name,
        'timestamp': timestamp.toIso8601String(),
        'from': fromRouteLabel,
        'to': toRouteLabel,
        'duplicatePush': isDuplicatePush,
        'screenTimeMs': screenTimeMs,
        'routeHashCode': routeHashCode,
      };

  @override
  String toString() {
    final buf = StringBuffer('[${kind.name.toUpperCase()}]');
    if (fromRouteLabel != null && fromRouteLabel!.isNotEmpty) {
      buf.write(' $fromRouteLabel -> $toRouteLabel');
    } else {
      buf.write(' $toRouteLabel');
    }
    if (isDuplicatePush) buf.write(' (duplicate push?)');
    if (screenTimeMs != null) {
      buf.write(' [screen: ${(screenTimeMs! / 1000).toStringAsFixed(1)}s]');
    }
    return buf.toString();
  }

  /// Same as [toString] but allows hiding screen duration (e.g. overlay UI).
  String describeForDisplay({bool includeScreenTime = true}) {
    if (includeScreenTime) return toString();
    final buf = StringBuffer('[${kind.name.toUpperCase()}]');
    if (fromRouteLabel != null && fromRouteLabel!.isNotEmpty) {
      buf.write(' $fromRouteLabel -> $toRouteLabel');
    } else {
      buf.write(' $toRouteLabel');
    }
    if (isDuplicatePush) buf.write(' (duplicate push?)');
    return buf.toString();
  }
}

enum RouteTransitionKind {
  push,
  pop,
  remove,
  replace,

  /// Tab or shell context change (not a [Navigator] route). See [FlutterRouteInspector.reportTabChange].
  tab,
}
