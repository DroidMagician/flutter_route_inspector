# Changelog

## 0.1.1

- `initialize(showScreenTimeOnOverlay: …)` to hide `[screen: …s]` in the overlay list only (exports still include timings).
- `reportTabChange` / `auxiliaryLabel` / `clearTabLabel` for bottom navigation and other tab switches that do not push a route.

## 0.1.0

- Initial release: `NavigatorObserver` integration, route name resolution with
  fallbacks, in-memory timeline, screen-time estimates, duplicate-push hints,
  plain-text and JSON-lines export, and optional draggable debug overlay.
