import 'dart:collection';

import 'package:flutter/foundation.dart';

import 'models/route_transition_event.dart';

/// In-memory timeline, screen durations, and export helpers.
class RouteHistoryStore extends ChangeNotifier {
  RouteHistoryStore({this.maxEvents = 500});

  final int maxEvents;

  final ListQueue<RouteTransitionEvent> _events = ListQueue<RouteTransitionEvent>();
  final Map<int, DateTime> _routeEnteredAt = {};
  String? _currentTopLabel;
  String? _auxiliaryLabel;

  UnmodifiableListView<RouteTransitionEvent> get events =>
      UnmodifiableListView(_events);

  String? get currentTopLabel => _currentTopLabel;

  /// Tab or shell segment (e.g. bottom navigation). Not from [Navigator].
  String? get auxiliaryLabel => _auxiliaryLabel;

  void setAuxiliaryLabel(String? label) {
    _auxiliaryLabel = label;
    notifyListeners();
  }

  void recordEvent(RouteTransitionEvent event) {
    _events.addLast(event);
    while (_events.length > maxEvents) {
      _events.removeFirst();
    }
    notifyListeners();
  }

  void setCurrentTop(String? label) {
    _currentTopLabel = label;
    notifyListeners();
  }

  void markRouteEntered(Object routeKey, DateTime at) {
    _routeEnteredAt[routeKey.hashCode] = at;
  }

  /// Returns milliseconds on route since [markRouteEntered], and clears marker.
  int? takeScreenTimeMs(Object routeKey, DateTime now) {
    final started = _routeEnteredAt.remove(routeKey.hashCode);
    if (started == null) return null;
    return now.difference(started).inMilliseconds;
  }

  void clear() {
    _events.clear();
    _routeEnteredAt.clear();
    _currentTopLabel = null;
    _auxiliaryLabel = null;
    notifyListeners();
  }

  String exportAsPlainText() {
    final sb = StringBuffer();
    for (final e in _events) {
      sb.writeln(e.toString());
    }
    return sb.toString();
  }

  String exportAsJsonLines() {
    final sb = StringBuffer();
    for (final e in _events) {
      sb.writeln(_encodeJson(e.toJson()));
    }
    return sb.toString();
  }

  String _encodeJson(Map<String, Object?> map) {
    final parts = <String>[];
    map.forEach((k, v) {
      if (v == null) return;
      final encoded = v is String ? _jsonString(v) : v.toString();
      parts.add('"$k":$encoded');
    });
    return '{${parts.join(',')}}';
  }

  String _jsonString(String s) {
    final escaped = s
        .replaceAll(r'\', r'\\')
        .replaceAll('"', r'\"')
        .replaceAll('\n', r'\n')
        .replaceAll('\r', r'\r');
    return '"$escaped"';
  }
}
