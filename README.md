# flutter_route_inspector

**Universal navigation debugger for Flutter** — not a router. Plug in observers,
optionally show a draggable overlay, and get route intelligence without migrating
routing code.

## Features

- **Auto-detect current screen** via the same `Navigator` stack your app already uses
- **Readable route labels** with fallbacks when `RouteSettings.name` is null
- **Optional floating overlay** (draggable) with recent transitions
- **Route transition history** with push / pop / remove / replace
- **Time on screen** while a route was top-most (push-away or pop)
- **Duplicate push hints** when the same resolved label is pushed on top of itself
- **Export** navigation logs as plain text or JSON Lines
- **Works with** Navigator 1.0, Navigator 2.0 / `Router`, **GetMaterialApp**,
  **GoRouter** (`observers`), **AutoRoute** (navigator observers on your app router),
  and any package that ultimately drives a Flutter `Navigator`

## Non-goals

This package does **not** own routing, deep links, or route state. It observes
transitions only.

## Setup

### 1. Initialize (typically in `main`)

```dart
import 'package:flutter_route_inspector/flutter_route_inspector.dart';

void main() {
  FlutterRouteInspector.initialize(
    showOverlay: true,
    showScreenTimeOnOverlay: false, // optional: hide [screen: …s] in overlay list
    debugPrintLogs: true,
  );
  runApp(const MyApp());
}
```

### 2. Wire the navigator key and observers

```dart
MaterialApp(
  navigatorKey: FlutterRouteInspector.navigatorKey,
  navigatorObservers: [
    ...FlutterRouteInspector.navigatorObservers,
    // ...your existing observers
  ],
  home: const Home(),
);
```

For **GoRouter**:

```dart
final goRouter = GoRouter(
  observers: [
    ...FlutterRouteInspector.navigatorObservers,
  ],
  routes: [
    // ...
  ],
);
```

For **GetX** (`GetMaterialApp`):

```dart
GetMaterialApp(
  navigatorKey: FlutterRouteInspector.navigatorKey,
  navigatorObservers: [
    ...FlutterRouteInspector.navigatorObservers,
  ],
  // ...
);
```

For **nested** `Navigator` widgets, pass the same observer list on each navigator
you want included. To ignore secondary navigators, keep
`onlyPrimaryNavigator: true` (default) and use the same `navigatorKey` as the
`MaterialApp` you are debugging.

## Bottom navigation & tabs

Switching tabs often **does not push a [Route]** — the shell route (e.g. your
`BottomNavigationBar` host) stays on top, so the observer still shows that shell
name only.

**Options:**

1. **Manual tab reporting (simplest)** — when the user changes tab, call:

   ```dart
   FlutterRouteInspector.reportTabChange(
     'OrdersTab',
     previousTab: 'HomeTab',
   );
   ```

   The overlay shows **Route:** (navigator top) and **Tab:** (last reported tab),
   and `[TAB]` lines appear in the timeline and exports. Use `clearTabLabel()` to
   clear the tab line without wiping history.

2. **Nested navigators** — if each tab has its own `Navigator`, add
   `...FlutterRouteInspector.navigatorObservers` to that navigator’s
   `navigatorObservers` so inner pushes are observed (may require
   `onlyPrimaryNavigator: false` and matching keys depending on your setup).

## Overlay: hide screen durations

`showScreenTimeOnOverlay: false` hides the `[screen: …s]` segment **in the overlay
list only**. Console lines and `exportLogsAsText()` / `exportLogsAsJsonLines()`
are unchanged so you can still collect timings elsewhere.

## Overlay: collapsed title, bounds, hide gesture

- **Collapsed** header shows the **current route** and **tab** (if set) instead of
  the static “Route Inspector” label so the bubble stays informative when minimized.
- The bubble **cannot be dragged off-screen**; it stays within the window (with
  safe-area margins).
- **Long-press** the bubble: a dimmed scrim and a **bottom strip** appear (similar
  in spirit to chat-head “remove” targets). **Drag the bubble into that strip** and
  release to hide the overlay. Tap the scrim to cancel.
- After hiding, call **`FlutterRouteInspector.presentOverlay()`** to attach the HUD
  again (navigation logging continues either way).

## Route naming fallbacks

Named routes are preferred. Otherwise labels are derived from:

1. `RouteSettings.name` when non-empty  
2. Common keys inside `settings.arguments` (`name`, `routeName`, `debugLabel`, …)  
3. A sanitized `route.runtimeType.toString()`  
4. `AnonymousRoute(<hash>)` as a last resort  

Anonymous `MaterialPageRoute` / `PageRouteBuilder` routes cannot recover the inner
widget type without extra instrumentation — give routes explicit `RouteSettings`
names in debug builds when you need stable analytics IDs.

## Logging & export

The overlay **Export** button copies the current plain-text log to the **clipboard**,
shows a **teal banner on the HUD** (“Copied to clipboard” or “Could not copy”) for
about **2.5 seconds**, and prints a short confirmation to the log callback /
`debugPrint`. **Clear** wipes the in-memory timeline. **Tap the header** (title bar)
to expand or collapse; **drag** the header to move the bubble.

Console output includes lines such as:

```text
[ROUTE PUSH] HomeScreen -> ProfileScreen
[SCREEN TIME] ProfileScreen: 12.4s
```

Programmatic export:

```dart
final text = FlutterRouteInspector.exportLogsAsText();
final jsonl = FlutterRouteInspector.exportLogsAsJsonLines();
```

Drive custom UI from `FlutterRouteInspector.debugStore` (`Listenable`).


See the `example/` app for a minimal runnable integration.

## License

See `LICENSE`.
