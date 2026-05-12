import 'package:flutter/widgets.dart';

/// Resolves a human-readable label for any [Route], including anonymous routes
/// and routes without [RouteSettings.name].
class RouteNameResolver {
  const RouteNameResolver();

  /// Best-effort label: named route, runtime type, or generic fallback.
  String resolve(Route<dynamic> route) {
    final settingsName = route.settings.name;
    if (settingsName != null && settingsName.trim().isNotEmpty) {
      return settingsName.trim();
    }

    final fromArguments = _nameFromArguments(route.settings.arguments);
    if (fromArguments != null) return fromArguments;

    final rt = route.runtimeType.toString();
    if (rt != 'Route' && rt != 'PageRoute<dynamic>') {
      return _sanitizeTypeName(rt);
    }

    return 'AnonymousRoute(${route.hashCode})';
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
