import 'dart:async';

/// Accept the next scanner event immediately, but apply results in scan order.
class ScanQueue {
  Future<void> _tail = Future.value();
  int _pending = 0;
  int get pending => _pending;
  String? _lastFrame;

  // A stationary QR should not cause repeated requests. Allow an explicit
  // retry, or the same code again after a different book passes the camera.
  bool acceptFrame(String code) {
    if (code.isEmpty || code == _lastFrame) return false;
    _lastFrame = code;
    return true;
  }

  void retryFrame() => _lastFrame = null;

  Future<bool> add(Future<bool> Function() read) {
    _pending++;
    final result = _tail.then((_) => read()).whenComplete(() => _pending--);
    // An error belongs to its caller. It must never poison later scans.
    _tail = result.then<void>((_) {}, onError: (Object _) {});
    return result;
  }
}
