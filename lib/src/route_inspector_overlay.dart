import 'package:flutter/material.dart';

import 'models/route_transition_event.dart';
import 'route_history_store.dart';

/// Draggable debug HUD for route timeline and current top route.
class RouteInspectorOverlay extends StatefulWidget {
  const RouteInspectorOverlay({
    super.key,
    required this.store,
    required this.onExport,
    required this.onClear,
    this.showScreenTimeOnOverlay = true,
  });

  final RouteHistoryStore store;
  final VoidCallback onExport;
  final VoidCallback onClear;

  /// When false, hides `[screen: …s]` segments in the timeline list only.
  final bool showScreenTimeOnOverlay;

  @override
  State<RouteInspectorOverlay> createState() => _RouteInspectorOverlayState();
}

class _RouteInspectorOverlayState extends State<RouteInspectorOverlay> {
  Offset _offset = const Offset(12, 120);
  bool _expanded = true;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
  }

  @override
  void dispose() {
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final events = widget.store.events;
    final tail = events.length > 20 ? events.sublist(events.length - 20) : events;

    return Positioned(
      left: _offset.dx,
      top: _offset.dy,
      child: GestureDetector(
        onPanUpdate: (d) => setState(() => _offset += d.delta),
        child: Material(
          elevation: 8,
          borderRadius: BorderRadius.circular(10),
          color: const Color(0xEE1E1E1E),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320, maxHeight: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _header(),
                if (_expanded) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Route: ${widget.store.currentTopLabel ?? '—'}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (widget.store.auxiliaryLabel != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              'Tab: ${widget.store.auxiliaryLabel}',
                              style: const TextStyle(
                                color: Colors.tealAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Colors.white24),
                  Flexible(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(8),
                      shrinkWrap: true,
                      itemCount: tail.length,
                      itemBuilder: (context, i) {
                        final e = tail[tail.length - 1 - i];
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text(
                            e.describeForDisplay(
                              includeScreenTime: widget.showScreenTimeOnOverlay,
                            ),
                            style: TextStyle(
                              color: e.isDuplicatePush
                                  ? Colors.orangeAccent
                                  : (e.kind == RouteTransitionKind.tab
                                      ? Colors.tealAccent
                                      : Colors.white70),
                              fontSize: 11,
                              height: 1.25,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  _actionsRow(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: const BoxDecoration(
        color: Color(0xFF2D2D2D),
        borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
      ),
      child: Row(
        children: [
          const Icon(Icons.route, color: Colors.tealAccent, size: 18),
          const SizedBox(width: 6),
          const Expanded(
            child: Text(
              'Route Inspector',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () => setState(() => _expanded = !_expanded),
            icon: Icon(
              _expanded ? Icons.expand_less : Icons.expand_more,
              color: Colors.white70,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  Widget _actionsRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
      child: Row(
        children: [
          TextButton(
            onPressed: widget.onExport,
            child: const Text('Export', style: TextStyle(fontSize: 12)),
          ),
          TextButton(
            onPressed: widget.onClear,
            child: const Text('Clear', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
