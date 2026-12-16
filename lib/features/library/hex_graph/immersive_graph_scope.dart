import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../main.dart' show appRouteObserver;

/// Manages landscape lock and `immersiveSticky` system bars for full-screen
/// hex graph routes, automatically releasing orientation (`[]`) and restoring
/// `edgeToEdge` whenever a subpage is pushed on top (`didPushNext`) or when
/// this route is disposed, and re-applying the user's chosen orientation when
/// returning (`didPopNext`).
class ImmersiveGraphScope extends StatefulWidget {
  const ImmersiveGraphScope({
    super.key,
    required this.landscape,
    required this.child,
  });

  final bool landscape;
  final Widget child;

  @override
  State<ImmersiveGraphScope> createState() => _ImmersiveGraphScopeState();
}

class _ImmersiveGraphScopeState extends State<ImmersiveGraphScope>
    with RouteAware {
  /// Active visible scopes currently requesting landscape + immersiveSticky.
  /// Prevents a popped graph route's `dispose()` from clobbering an underlying
  /// graph route that already resumed in `didPopNext()`.
  static final Set<_ImmersiveGraphScopeState> _activeLandscapeScopes = {};

  ModalRoute<void>? _route;
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _applyCurrent();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = ModalRoute.of(context);
    if (next != _route) {
      if (_route != null) appRouteObserver.unsubscribe(this);
      _route = next;
      if (next != null) appRouteObserver.subscribe(this, next);
    }
  }

  @override
  void didUpdateWidget(covariant ImmersiveGraphScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.landscape != widget.landscape && !_covered) {
      _applyCurrent();
    }
  }

  @override
  void didPushNext() {
    _covered = true;
    _activeLandscapeScopes.remove(this);
    if (_activeLandscapeScopes.isEmpty) {
      _restoreDefault();
    }
  }

  @override
  void didPopNext() {
    _covered = false;
    _applyCurrent();
  }

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    _activeLandscapeScopes.remove(this);
    if (_activeLandscapeScopes.isEmpty) {
      _restoreDefault();
    }
    super.dispose();
  }

  void _applyCurrent() {
    if (widget.landscape && !_covered) {
      _activeLandscapeScopes.add(this);
      unawaited(
        SystemChrome.setPreferredOrientations(const [
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]),
      );
      unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
      );
    } else {
      _activeLandscapeScopes.remove(this);
      if (_activeLandscapeScopes.isEmpty) {
        _restoreDefault();
      }
    }
  }

  void _restoreDefault() {
    unawaited(SystemChrome.setPreferredOrientations(const []));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Releases landscape lock and system bars immediately before pushing a reader,
/// operator, entry, material, collection, or inline wiki subpage from a hex
/// graph; [ImmersiveGraphScope.didPopNext] automatically restores landscape
/// when the subpage pops.
Future<T?> pushSubpageFromGraph<T>(BuildContext context, Route<T> route) {
  unawaited(SystemChrome.setPreferredOrientations(const []));
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  return Navigator.of(context).push(route);
}
