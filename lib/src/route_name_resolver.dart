import 'package:flutter/cupertino.dart' show CupertinoPageRoute;
import 'package:flutter/material.dart' show MaterialPageRoute;
import 'package:flutter/widgets.dart';

/// Resolves a human-readable label for any [Route], including anonymous routes
/// and routes without [RouteSettings.name].
class RouteNameResolver {
  const RouteNameResolver();

  /// Best-effort label: named route, [RouteSettings.arguments], inner page
  /// widget type (when [hostContext] is provided for standard page routes),
  /// then route runtime type, then a generic fallback.
  ///
  /// Pass the navigator [BuildContext] (e.g. [Route.navigator]`.context` or
  /// [NavigatorState.context]) so anonymous [MaterialPageRoute] /
  /// [CupertinoPageRoute] / [PageRouteBuilder] can be labeled from their
  /// `builder` / `pageBuilder` without a [RouteSettings.name].
  String resolve(Route<dynamic> route, [BuildContext? hostContext]) {
    final settingsName = route.settings.name;
    if (settingsName != null && settingsName.trim().isNotEmpty) {
      return settingsName.trim();
    }

    final fromArguments = _nameFromArguments(route.settings.arguments);
    if (fromArguments != null) return fromArguments;

    final fromBuilder = _tryLabelFromStandardPageBuilders(route, hostContext);
    if (fromBuilder != null && fromBuilder.isNotEmpty) {
      return fromBuilder;
    }

    final rt = route.runtimeType.toString();
    if (rt != 'Route' && rt != 'PageRoute<dynamic>') {
      return _sanitizeTypeName(rt);
    }

    return 'AnonymousRoute(${route.hashCode})';
  }

  String? _tryLabelFromStandardPageBuilders(
    Route<dynamic> route,
    BuildContext? host,
  ) {
    if (host == null || !host.mounted) return null;
    try {
      if (route is MaterialPageRoute) {
        return _labelFromRootWidget(route.builder(host));
      }
      if (route is CupertinoPageRoute) {
        return _labelFromRootWidget(route.builder(host));
      }
      if (route is PageRouteBuilder) {
        const anim = AlwaysStoppedAnimation<double>(1.0);
        return _labelFromRootWidget(
          route.pageBuilder(host, anim, anim),
        );
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  /// Strips common framework wrappers so e.g. [KeyedSubtree] around the real
  /// page does not hide the page type.
  String? _labelFromRootWidget(Widget? widget) {
    Widget? w = widget;
    for (var i = 0; i < 12; i++) {
      if (w == null) return null;
      final Widget? peeled = _peelIfWrapper(w);
      if (peeled == null) break;
      w = peeled;
    }
    if (w == null) return null;
    final type = w.runtimeType.toString();
    if (type == 'Widget' ||
        type == 'StatelessWidget' ||
        type == 'StatefulWidget') {
      return null;
    }
    return type;
  }

  /// Returns the single child when [w] is a known layout/inherited wrapper.
  Widget? _peelIfWrapper(Widget w) {
    if (w is KeyedSubtree) return w.child;
    if (w is Semantics) return w.child;
    if (w is ExcludeSemantics) return w.child;
    if (w is RepaintBoundary) return w.child;
    if (w is IgnorePointer) return w.child;
    if (w is Offstage) return w.child;
    if (w is FractionalTranslation) return w.child;
    if (w is SizedBox) return w.child;
    if (w is Center) return w.child;
    if (w is Padding) return w.child;
    if (w is Align) return w.child;
    if (w is ColoredBox) return w.child;
    if (w is DecoratedBox) return w.child;
    if (w is Directionality) return w.child;
    if (w is MediaQuery) return w.child;
    return null;
  }

  String? _nameFromArguments(Object? args) {
    if (args == null) return null;
    if (args is String && args.trim().isNotEmpty) return args.trim();
    if (args is Widget) {
      final w = args.runtimeType.toString();
      if (w != 'Widget' && w != 'StatelessWidget' && w != 'StatefulWidget') {
        return w;
      }
    }
    if (args is Map) {
      for (final key in const ['name', 'routeName', 'debugLabel', 'title']) {
        final v = args[key];
        if (v is String && v.trim().isNotEmpty) return v.trim();
      }
    }
    return null;
  }

  String _sanitizeTypeName(String raw) {
    var s = raw;
    const noise = <String>[
      'MaterialPageRoute',
      'CupertinoPageRoute',
      'PageRouteBuilder',
      'ModalRoute',
      'OverlayRoute',
      '<dynamic>',
      '<Object?>',
      '<void>',
    ];
    for (final n in noise) {
      s = s.replaceAll(n, '');
    }
    s = s.replaceAll(RegExp(r'[<>]'), '').trim();
    if (s.isEmpty) return raw;
    return s;
  }
}
