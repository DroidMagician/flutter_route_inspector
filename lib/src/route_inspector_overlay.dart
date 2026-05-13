import 'dart:async';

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
    this.onUserDismissOverlay,
  });

  final RouteHistoryStore store;

  /// Copy logs to clipboard (or similar). Return `true` if the export succeeded.
  final Future<bool> Function() onExport;
  final VoidCallback onClear;

  /// When false, hides `[screen: …s]` segments in the timeline list only.
  final bool showScreenTimeOnOverlay;

  /// Called when the user drops the bubble on the remove strip (Messenger-style).
  final VoidCallback? onUserDismissOverlay;

  @override
  State<RouteInspectorOverlay> createState() => _RouteInspectorOverlayState();
}

class _RouteInspectorOverlayState extends State<RouteInspectorOverlay> {
  static const double _edgeMargin = 8;
  static const double _removeStripHeight = 112;

  final GlobalKey _bubbleKey = GlobalKey();
  final GlobalKey _stripKey = GlobalKey();

  Offset _offset = const Offset(12, 120);
  bool _expanded = true;
  bool _removeZoneVisible = false;
  bool _dragOverRemoveZone = false;
  Timer? _removeZoneTimer;

  /// Brief HUD message after export (e.g. "Copied to clipboard").
  String? _exportBannerText;
  Timer? _exportBannerTimer;

  @override
  void initState() {
    super.initState();
    widget.store.addListener(_onStore);
    WidgetsBinding.instance.addPostFrameCallback((_) => _clampToScreen());
  }

  @override
  void dispose() {
    _removeZoneTimer?.cancel();
    _exportBannerTimer?.cancel();
    widget.store.removeListener(_onStore);
    super.dispose();
  }

  void _toggleExpanded() {
    setState(() => _expanded = !_expanded);
    _scheduleClamp();
  }

  Future<void> _handleExport() async {
    final ok = await widget.onExport();
    if (!mounted) return;
    _exportBannerTimer?.cancel();
    setState(() {
      _exportBannerText = ok ? 'Copied to clipboard' : 'Could not copy';
    });
    _exportBannerTimer = Timer(const Duration(milliseconds: 2500), () {
      if (!mounted) return;
      setState(() => _exportBannerText = null);
      _scheduleClamp();
    });
    _scheduleClamp();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  String get _collapsedHeaderTitle {
    final route = widget.store.currentTopLabel;
    final tab = widget.store.auxiliaryLabel;
    if (route != null && route.isNotEmpty) {
      if (tab != null && tab.isNotEmpty) return '$route · $tab';
      return route;
    }
    if (tab != null && tab.isNotEmpty) return tab;
    return '—';
  }

  void _scheduleClamp() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _clampToScreen();
      setState(() {});
    });
  }

  void _clampToScreen() {
    final ctx = _bubbleKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    final bubble = ctx.findRenderObject();
    if (bubble is! RenderBox || !bubble.hasSize) return;

    final media = MediaQuery.of(ctx);
    final size = media.size;
    final pad = media.padding;

    final w = bubble.size.width;
    final h = bubble.size.height;

    final minX = _edgeMargin;
    final maxX = size.width - w - _edgeMargin;
    final minY = _edgeMargin + pad.top;
    final maxY = size.height - h - _edgeMargin - pad.bottom;

    if (maxX < minX || maxY < minY) return;

    _offset = Offset(
      _offset.dx.clamp(minX, maxX),
      _offset.dy.clamp(minY, maxY),
    );
  }

  void _onPanUpdate(DragUpdateDetails d) {
    setState(() {
      _offset += d.delta;
    });
    _clampToScreen();
    if (_removeZoneVisible) {
      _updateDragOverRemove();
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (_removeZoneVisible && _dragOverRemoveZone && widget.onUserDismissOverlay != null) {
      _cancelRemoveZone();
      widget.onUserDismissOverlay!();
      return;
    }
    _dragOverRemoveZone = false;
    if (_removeZoneVisible) {
      setState(() {});
    }
  }

  void _activateRemoveZone() {
    _removeZoneTimer?.cancel();
    setState(() {
      _removeZoneVisible = true;
      _dragOverRemoveZone = false;
    });
    _removeZoneTimer = Timer(const Duration(seconds: 10), () {
      if (!mounted) return;
      setState(() {
        _removeZoneVisible = false;
        _dragOverRemoveZone = false;
      });
    });
  }

  void _cancelRemoveZone() {
    _removeZoneTimer?.cancel();
    _removeZoneTimer = null;
    setState(() {
      _removeZoneVisible = false;
      _dragOverRemoveZone = false;
    });
  }

  void _updateDragOverRemove() {
    final bubbleCtx = _bubbleKey.currentContext;
    final stripCtx = _stripKey.currentContext;
    if (bubbleCtx == null || stripCtx == null) return;
    final bubble = bubbleCtx.findRenderObject();
    final strip = stripCtx.findRenderObject();
    if (bubble is! RenderBox || strip is! RenderBox) return;
    if (!bubble.hasSize || !strip.hasSize) return;

    final bubbleRect = bubble.localToGlobal(Offset.zero) & bubble.size;
    final stripRect = strip.localToGlobal(Offset.zero) & strip.size;
    final center = bubbleRect.center;
    final over = stripRect.contains(center);
    if (over != _dragOverRemoveZone) {
      setState(() => _dragOverRemoveZone = over);
    }
  }

  @override
  Widget build(BuildContext context) {
    final events = widget.store.events;
    final tail = events.length > 20 ? events.sublist(events.length - 20) : events;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (_removeZoneVisible) ...[
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _cancelRemoveZone,
              child: Container(color: Colors.black.withValues(alpha: 0.35)),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _removeStripHeight,
            child: KeyedSubtree(
              key: _stripKey,
              child: _RemoveStrip(
                highlighted: _dragOverRemoveZone,
              ),
            ),
          ),
        ],
        Positioned(
          left: _offset.dx,
          top: _offset.dy,
          child: KeyedSubtree(
            key: _bubbleKey,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(10),
              color: const Color(0xEE1E1E1E),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320, maxHeight: 420),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    /// Drag / long-press / tap on the header only so [TextButton]s
                    /// and the list receive taps.
                    GestureDetector(
                      onTap: _toggleExpanded,
                      onLongPress:
                          widget.onUserDismissOverlay != null ? _activateRemoveZone : null,
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      behavior: HitTestBehavior.opaque,
                      child: _header(),
                    ),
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
                    if (_exportBannerText != null) _exportBanner(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _header() {
    final title = _expanded ? 'Route Inspector' : _collapsedHeaderTitle;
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
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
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
            onPressed: _toggleExpanded,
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
            onPressed: _handleExport,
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

  Widget _exportBanner() {
    final text = _exportBannerText!;
    return Material(
      color: const Color(0xE0007D6E),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        child: Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _RemoveStrip extends StatelessWidget {
  const _RemoveStrip({required this.highlighted});

  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final bg = highlighted ? const Color(0xFFB71C1C) : const Color(0xDD424242);
    return Material(
      color: bg,
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.close,
              size: 40,
              color: highlighted ? Colors.white : Colors.white70,
            ),
            const SizedBox(height: 6),
            Text(
              highlighted ? 'Release to hide overlay' : 'Drag bubble here to hide',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: highlighted ? Colors.white : Colors.white70,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
