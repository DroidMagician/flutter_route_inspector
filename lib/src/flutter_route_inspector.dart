import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/route_transition_event.dart';
import 'route_history_store.dart';
import 'route_inspector_navigator_observer.dart';
import 'route_inspector_overlay.dart';
import 'route_name_resolver.dart';

/// Universal navigation debugger: observers, timeline, overlay, exports.
///
/// This is **not** a router. It attaches to Flutter's [Navigator] via
/// [navigatorObservers] and optional [navigatorKey].
class FlutterRouteInspector {
  FlutterRouteInspector._();

  static final GlobalKey<NavigatorState> _defaultNavigatorKey =
      GlobalKey<NavigatorState>();

  static RouteHistoryStore _store = RouteHistoryStore();
  static final RouteNameResolver _resolver = const RouteNameResolver();
  static late RouteInspectorNavigatorObserver _observer;

  static bool _initialized = false;
  static bool _showOverlay = false;
  static bool _overlayUserDismissed = false;
  static bool _showScreenTimeOnOverlay = true;
  static OverlayEntry? _overlayEntry;
  static GlobalKey<NavigatorState> _navigatorKeyRef = _defaultNavigatorKey;
  static bool _debugPrintLogs = true;
  static void Function(String message)? _onLog;

  /// Key to pass to [MaterialApp.navigatorKey] (or router apps that expose one)
  /// so the overlay can attach and navigation can be targeted.
  static GlobalKey<NavigatorState> get navigatorKey => _navigatorKeyRef;

  /// Spread into [MaterialApp.navigatorObservers], [GetMaterialApp], GoRouter
  /// `observers`, nested [Navigator] widgets, etc.
  static List<NavigatorObserver> get navigatorObservers {
    _ensureInitialized();
    return <NavigatorObserver>[_observer];
  }

  /// One-time setup. Safe to call from `main()` before [runApp].
  static void initialize({
    bool showOverlay = false,
    bool showScreenTimeOnOverlay = true,
    GlobalKey<NavigatorState>? navigatorKeyOverride,
    bool debugPrintLogs = true,
    void Function(String message)? onLog,
    int maxHistoryEvents = 500,
    bool onlyPrimaryNavigator = true,
    bool clearHistoryOnInitialize = false,
  }) {
    WidgetsFlutterBinding.ensureInitialized();
    _showOverlay = showOverlay;
    if (showOverlay) {
      _overlayUserDismissed = false;
    }
    _showScreenTimeOnOverlay = showScreenTimeOnOverlay;
    _debugPrintLogs = debugPrintLogs;
    _onLog = onLog;
    _navigatorKeyRef = navigatorKeyOverride ?? _defaultNavigatorKey;

    if (maxHistoryEvents != _store.maxEvents) {
      _store = RouteHistoryStore(maxEvents: maxHistoryEvents);
    } else if (clearHistoryOnInitialize) {
      _store.clear();
    }

    _observer = RouteInspectorNavigatorObserver(
      store: _store,
      resolver: _resolver,
      onLog: _emitLog,
      navigatorKey: _navigatorKeyRef,
      onlyPrimaryNavigator: onlyPrimaryNavigator,
    );
    RouteInspectorNavigatorObserver.postNavigationHook = _showOverlay ? refreshOverlay : null;
    _initialized = true;

    if (showOverlay) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _tryInstallOverlay());
    }

    final entry = _overlayEntry;
    if (entry != null && entry.mounted) {
      entry.markNeedsBuild();
    }
  }

  static void _ensureInitialized() {
    if (_initialized) return;
    initialize();
  }

  static void _emitLog(String line) {
    _onLog?.call(line);
    if (_debugPrintLogs) {
      debugPrint(line);
    }
  }

  static bool get isInitialized => _initialized;

  /// Latest resolved top route label, if known.
  static String? get currentRouteLabel => _store.currentTopLabel;

  /// Optional tab / segment label from [reportTabChange] (not from [Navigator]).
  static String? get auxiliaryLabel => _store.auxiliaryLabel;

  /// Immutable copy of the in-memory event timeline.
  static List<RouteTransitionEvent> get events =>
      List<RouteTransitionEvent>.from(_store.events);

  /// Store for binding custom UI (e.g. [ListenableBuilder]).
  static RouteHistoryStore get debugStore => _store;

  /// Plain-text export (one event per line).
  static String exportLogsAsText() => _store.exportAsPlainText();

  /// JSON-lines style export for quick tooling ingestion.
  static String exportLogsAsJsonLines() => _store.exportAsJsonLines();

  static void clearLogs() => _store.clear();

  /// Report bottom navigation (or other non-route) context so the overlay and
  /// timeline stay accurate when switching tabs does not push a [Route].
  ///
  /// Call from your `onTap` / `TabController` listener with a stable label per tab.
  static void reportTabChange(
    String tabLabel, {
    String? previousTab,
    bool logToConsole = true,
  }) {
    _ensureInitialized();
    final now = DateTime.now();
    _store.setAuxiliaryLabel(tabLabel);
    _store.recordEvent(
      RouteTransitionEvent(
        kind: RouteTransitionKind.tab,
        timestamp: now,
        fromRouteLabel: previousTab,
        toRouteLabel: tabLabel,
      ),
    );
    if (logToConsole) {
      final from = previousTab != null && previousTab.isNotEmpty ? '$previousTab -> ' : '';
      _emitLog('[TAB] $from$tabLabel');
    }
  }

  /// Clears [auxiliaryLabel] without clearing the full navigation log.
  static void clearTabLabel() {
    _ensureInitialized();
    _store.setAuxiliaryLabel(null);
  }

  /// Attempts to attach the overlay after the navigator exists.
  static void refreshOverlay() {
    if (!_initialized || !_showOverlay || _overlayUserDismissed) return;
    _tryInstallOverlay();
  }

  /// Shows the HUD again after the user hid it with drag-to-remove.
  static void presentOverlay() {
    if (!_initialized || !_showOverlay) return;
    _overlayUserDismissed = false;
    _tryInstallOverlay();
  }

  static void _tryInstallOverlay() {
    final overlay = _navigatorKeyRef.currentState?.overlay;
    if (overlay == null) return;
    if (_overlayUserDismissed) return;

    // Keep at most one [OverlayEntry]. Do not use [OverlayEntry.mounted] to
    // decide whether to insert again: it is false briefly right after
    // [OverlayState.insert] (before the first build) and can stay false while
    // the entry is still listed under an opaque route — both cases led to a
    // second insert and two stacked HUDs.
    if (_overlayEntry != null) {
      return;
    }

    _overlayEntry = OverlayEntry(
      builder: (context) {
        return Stack(
          children: [
            RouteInspectorOverlay(
              store: _store,
              showScreenTimeOnOverlay: _showScreenTimeOnOverlay,
              onExport: () async {
                try {
                  final text = exportLogsAsText();
                  await Clipboard.setData(ClipboardData(text: text));
                  _emitLog(
                    '[EXPORT] Copied ${text.length} characters to clipboard '
                    '(plain text).',
                  );
                  return true;
                } catch (e, st) {
                  _emitLog('[EXPORT] Clipboard failed: $e');
                  FlutterError.reportError(
                    FlutterErrorDetails(exception: e, stack: st),
                  );
                  return false;
                }
              },
              onClear: clearLogs,
              onUserDismissOverlay: _userDismissOverlayHud,
            ),
          ],
        );
      },
    );
    overlay.insert(_overlayEntry!);
  }

  /// Removes the overlay entry if present.
  static void disposeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
    _overlayUserDismissed = false;
    RouteInspectorNavigatorObserver.postNavigationHook = null;
  }

  static void _userDismissOverlayHud() {
    _overlayUserDismissed = true;
    _overlayEntry?.remove();
    _overlayEntry = null;
    _emitLog(
      '[ROUTE INSPECTOR] Overlay hidden. Call FlutterRouteInspector.presentOverlay() '
      'to show it again.',
    );
  }
}
