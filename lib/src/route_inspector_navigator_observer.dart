import 'package:flutter/widgets.dart';

import 'models/route_transition_event.dart';
import 'route_history_store.dart';
import 'route_name_resolver.dart';

/// Observes [Navigator] transitions for any routing package that uses Flutter's
/// navigator (Navigator 1 / 2, GetMaterialApp, GoRouter, AutoRoute, etc.).
class RouteInspectorNavigatorObserver extends NavigatorObserver {
  RouteInspectorNavigatorObserver({
    required this.store,
    required this.resolver,
    required this.onLog,
    this.navigatorKey,
    this.onlyPrimaryNavigator = true,
  });

  /// Called after the observer applies stack updates (overlay retry, etc.).
  static void Function()? postNavigationHook;

  final RouteHistoryStore store;
  final RouteNameResolver resolver;
  final void Function(String line) onLog;
  final GlobalKey<NavigatorState>? navigatorKey;
  final bool onlyPrimaryNavigator;

  final List<Route<dynamic>> _stack = [];

  BuildContext? _hostContextFor(Route<dynamic> route) =>
      route.navigator?.context ?? navigatorKey?.currentContext;

  String _label(Route<dynamic> route) =>
      resolver.resolve(route, _hostContextFor(route));

  void _schedule(void Function() fn) {
    WidgetsBinding.instance.addPostFrameCallback((_) => fn());
  }

  bool _shouldHandle(Route<dynamic> route) {
    if (!onlyPrimaryNavigator || navigatorKey == null) return true;
    final state = navigatorKey!.currentState;
    if (state == null) return true;
    return route.navigator == state;
  }

  void _flushTopChanged() {
    final top = _stack.isEmpty ? null : _stack.last;
    store.setCurrentTop(top == null ? null : _label(top));
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPush(route, previousRoute);
    void handle() {
      if (!_shouldHandle(route)) return;
      final now = DateTime.now();
      final to = _label(route);
      final from = previousRoute != null ? _label(previousRoute) : null;
      final previousTop = _stack.isEmpty ? null : _stack.last;
      final duplicate = previousTop != null &&
          _label(previousTop) == to &&
          !identical(previousTop, route);

      if (previousTop != null) {
        final coveredMs = store.takeScreenTimeMs(previousTop, now);
        if (coveredMs != null) {
          onLog(
            '[SCREEN TIME] ${_label(previousTop)}: '
            '${(coveredMs / 1000).toStringAsFixed(1)}s',
          );
        }
      }

      _stack.add(route);
      store.markRouteEntered(route, now);

      final event = RouteTransitionEvent(
        kind: RouteTransitionKind.push,
        timestamp: now,
        fromRouteLabel: from,
        toRouteLabel: to,
        isDuplicatePush: duplicate,
        routeHashCode: route.hashCode,
      );
      store.recordEvent(event);
      onLog('[ROUTE PUSH] ${_formatPush(from, to)}${duplicate ? ' (duplicate push?)' : ''}');
      _flushTopChanged();
      postNavigationHook?.call();
    }

    _schedule(handle);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didPop(route, previousRoute);
    void handle() {
      if (!_shouldHandle(route)) return;
      final now = DateTime.now();
      final popped = _label(route);
      final backTo = previousRoute != null ? _label(previousRoute) : null;

      _stack.remove(route);
      final screenMs = store.takeScreenTimeMs(route, now);

      final event = RouteTransitionEvent(
        kind: RouteTransitionKind.pop,
        timestamp: now,
        fromRouteLabel: popped,
        toRouteLabel: backTo ?? '(none)',
        screenTimeMs: screenMs,
        routeHashCode: route.hashCode,
      );
      store.recordEvent(event);
      if (screenMs != null) {
        onLog('[SCREEN TIME] $popped: ${(screenMs / 1000).toStringAsFixed(1)}s');
      }
      onLog('[ROUTE POP] $popped -> ${backTo ?? '(none)'}');

      if (previousRoute != null) {
        store.markRouteEntered(previousRoute, now);
      }
      _flushTopChanged();
      postNavigationHook?.call();
    }

    _schedule(handle);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    super.didRemove(route, previousRoute);
    void handle() {
      if (!_shouldHandle(route)) return;
      final now = DateTime.now();
      _stack.remove(route);
      store.takeScreenTimeMs(route, now);
      final event = RouteTransitionEvent(
        kind: RouteTransitionKind.remove,
        timestamp: now,
        fromRouteLabel: _label(route),
        toRouteLabel: previousRoute != null
            ? _label(previousRoute)
            : (_stack.isEmpty ? '(none)' : _label(_stack.last)),
        routeHashCode: route.hashCode,
      );
      store.recordEvent(event);
      onLog('[ROUTE REMOVE] ${event.fromRouteLabel} -> ${event.toRouteLabel}');
      if (previousRoute != null) {
        store.markRouteEntered(previousRoute, now);
      }
      _flushTopChanged();
      postNavigationHook?.call();
    }

    _schedule(handle);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    super.didReplace(newRoute: newRoute, oldRoute: oldRoute);
    void handle() {
      if (newRoute == null) return;
      if (!_shouldHandle(newRoute)) return;
      final now = DateTime.now();
      final to = _label(newRoute);
      final from = oldRoute != null ? _label(oldRoute) : null;

      if (oldRoute != null) {
        final i = _stack.indexOf(oldRoute);
        if (i >= 0) {
          _stack[i] = newRoute;
        } else {
          _stack.add(newRoute);
        }
        store.takeScreenTimeMs(oldRoute, now);
      } else {
        _stack.add(newRoute);
      }
      store.markRouteEntered(newRoute, now);

      final event = RouteTransitionEvent(
        kind: RouteTransitionKind.replace,
        timestamp: now,
        fromRouteLabel: from,
        toRouteLabel: to,
        routeHashCode: newRoute.hashCode,
      );
      store.recordEvent(event);
      onLog('[ROUTE REPLACE] ${from ?? '?'} -> $to');
      _flushTopChanged();
      postNavigationHook?.call();
    }

    _schedule(handle);
  }

  String _formatPush(String? from, String to) {
    if (from == null || from.isEmpty) return to;
    return '$from -> $to';
  }
}
