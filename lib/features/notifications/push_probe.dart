import 'dart:async';
import 'dart:developer' as developer;

import '../../core/network/api_client.dart';

abstract interface class PushGateway {
  Future<void> initialize();
  Future<bool> alreadyAllowed();
  Future<bool> allowNotifications();
  Future<String?> registrationToken();
  Stream<String> get tokens;
  Stream<String> get messages;
}

enum ProbeStatus { idle, activating, denied, ready, failed }

class PushProbe {
  final PushGateway gateway;
  final void Function() changed;
  final Future<void> Function(String? token) register;
  PushProbe(this.gateway, this.changed, this.register, {this.onNotice});
  final void Function()? onNotice;

  ProbeStatus status = ProbeStatus.idle;
  String? token;
  String? lastMessage;
  String? problem;
  StreamSubscription<String>? _tokens;
  StreamSubscription<String>? _messages;
  bool _disposed = false;
  bool _checking = false;
  bool _allowed = false;
  int _revision = 0;
  Future<void> _writes = Future.value();

  Future<void> activate({bool ask = true}) async {
    if (_disposed || _checking) return;
    _checking = true;
    _allowed = false;
    problem = null;
    status = ProbeStatus.activating;
    changed();
    var step = 'iniciar Firebase';
    try {
      await gateway.initialize().timeout(const Duration(seconds: 15));
      if (_disposed) return;
      step = 'consultar permisos';
      final allowed = ask
          ? await gateway.allowNotifications()
          : await gateway.alreadyAllowed();
      if (_disposed) return;
      if (!allowed) {
        await _sync(null, ask ? ProbeStatus.denied : ProbeStatus.idle);
        return;
      }
      _allowed = true;
      _messages ??= gateway.messages.listen((message) {
        if (_disposed || !_allowed) return;
        lastMessage = message;
        onNotice?.call();
        changed();
      }, onError: (Object e) => _fail('recibir el aviso', e));
      _tokens ??= gateway.tokens.listen((value) {
        if (!_disposed && _allowed && value.isNotEmpty) {
          unawaited(_sync(value, ProbeStatus.ready));
        }
      }, onError: (Object e) => _fail('observar el token FCM', e));
      final start = _revision;
      step = 'obtener el token FCM';
      final value = await gateway.registrationToken().timeout(
        const Duration(seconds: 20),
      );
      if (_disposed) return;
      if (_revision != start) {
        await _writes;
      } else if (value != null && value.isNotEmpty) {
        await _sync(value, ProbeStatus.ready);
      } else {
        throw StateError('Token vacío');
      }
    } catch (e) {
      if (status != ProbeStatus.ready) _fail(step, e);
    } finally {
      _checking = false;
    }
  }

  Future<void> _sync(String? value, ProbeStatus done) {
    final version = ++_revision;
    status = ProbeStatus.activating;
    changed();
    _writes = _writes.then((_) async {
      if (_disposed || version != _revision) return;
      try {
        await register(value);
        if (_disposed || version != _revision) return;
        token = value;
        status = done;
        problem = null;
        changed();
      } catch (e) {
        if (version == _revision) _fail('actualizar el vínculo en Laravel', e);
      }
    });
    return _writes;
  }

  void _fail(String step, Object error) {
    if (_disposed) return;
    final code = error is ApiError ? error.status : null;
    developer.log(
      'No se pudo $step (${error.runtimeType}, HTTP ${code ?? "—"}).',
      name: 'AulaFamilias',
    );
    problem = code == 412
        ? 'Cierra sesión y vuelve a ingresar para vincular este celular.'
        : 'No se pudo $step. Reintenta.';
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
