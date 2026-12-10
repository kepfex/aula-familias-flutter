import 'dart:async';

abstract interface class PushGateway {
  Future<void> initialize();
  Future<bool> allowNotifications();
  Future<String?> registrationToken();
  Stream<String> get tokens;
  Stream<String> get messages;
}

enum ProbeStatus { idle, activating, denied, ready, failed }

/// Prueba de transporte por instalación. No almacena datos de la familia.
class PushProbe {
  final PushGateway gateway;
  final void Function() changed;
  PushProbe(this.gateway, this.changed);

  ProbeStatus status = ProbeStatus.idle;
  String? token;
  String? lastMessage;
  StreamSubscription<String>? _tokens;
  StreamSubscription<String>? _messages;
  bool _disposed = false;

  Future<void> activate() async {
    if (_disposed || status == ProbeStatus.activating) return;
    status = ProbeStatus.activating;
    token = null;
    changed();
    try {
      await gateway.initialize().timeout(const Duration(seconds: 15));
      if (_disposed) return;
      _messages ??= gateway.messages.listen((message) {
        if (_disposed) return;
        lastMessage = message;
        changed();
      }, onError: _fail);
      final allowed = await gateway.allowNotifications();
      if (_disposed) return;
      if (!allowed) {
        status = ProbeStatus.denied;
        changed();
        return;
      }
      _tokens ??= gateway.tokens.listen((value) {
        if (_disposed || status == ProbeStatus.denied || value.isEmpty) return;
        token = value;
        status = ProbeStatus.ready;
        changed();
      }, onError: _fail);
      final value = await gateway.registrationToken().timeout(
        const Duration(seconds: 20),
      );
      if (_disposed) return;
      token ??= value;
      status = token == null || token!.isEmpty
          ? ProbeStatus.failed
          : ProbeStatus.ready;
      changed();
    } on Exception catch (error) {
      _fail(error);
    }
  }

  void _fail(Object error) {
    if (_disposed) return;
    token = null;
    status = ProbeStatus.failed;
    changed();
  }

  void dispose() {
    _disposed = true;
    _tokens?.cancel();
    _messages?.cancel();
    token = null;
    lastMessage = null;
  }
}
