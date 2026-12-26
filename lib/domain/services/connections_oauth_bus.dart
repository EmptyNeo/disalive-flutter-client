import 'dart:async';

import 'package:disalive/domain/services/app_deep_link.dart';

class ConnectionsOAuthBus {
  final _controller =
      StreamController<ConnectionCallbackDeepLinkTarget>.broadcast();

  Stream<ConnectionCallbackDeepLinkTarget> get stream => _controller.stream;

  bool get hasListeners => _controller.hasListener;

  void emit(ConnectionCallbackDeepLinkTarget callback) {
    if (!_controller.isClosed) {
      _controller.add(callback);
    }
  }

  void dispose() {
    _controller.close();
  }
}
