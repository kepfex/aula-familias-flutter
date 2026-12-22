import 'dart:async';
import 'dart:developer' as developer;

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

import '../../core/network/api_client.dart';

abstract interface class PushGateway {
  Future<void> initialize();
  Future<bool> alreadyAllowed();
  Future<bool> allowNotifications();
  Future<String?> registrationToken();
  Stream<String> get tokens;
  Stream<String> get messages;
}

enum ProbeStatus { idle, activating, retrying, denied, ready, failed }

class _EmptyPushToken implements Exception {
  const _EmptyPushToken();
}

class PushProbe {
  final PushGateway gateway;
  final void Function() changed;
  final Future<void> Function(String? token) register;
  PushProbe(
    this.gateway,
    this.changed,
    this.register, {
    this.onNotice,
    this.retryDelays = const [
      Duration(seconds: 5),
      Duration(seconds: 15),
      Duration(seconds: 30),
      Duration(seconds: 60),
    ],
  });

  final List<Duration> retryDelays;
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
  int _retryIndex = 0;
  Timer? _retryTimer;
  Future<void> _writes = Future.value();

  Future<void> activate({bool ask = true}) async {
    if (_disposed || _checking) return;
    // Un toque manual o una vuelta a la app inicia un nuevo ciclo.
    _cancelRetry(reset: true);
    await _activate(ask: ask);
  }

  Future<void> _activate({required bool ask}) async {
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
        throw const _EmptyPushToken();
      }
    } catch (e) {
      if (status != ProbeStatus.ready && status != ProbeStatus.retrying) {
        _fail(step, e);
      }
    } finally {
      _checking = false;
      _scheduleRetry();
    }
  }

  Future<void> _sync(String? value, ProbeStatus done) {
    if (_disposed) return Future.value();
    // Si el SDK renueva el token durante la espera, evita otra solicitud.
    _cancelRetry();
    final version = ++_revision;
    status = ProbeStatus.activating;
    changed();
    _writes = _writes.then((_) async {
      if (_disposed || version != _revision) return;
      try {
        await register(value);
        if (_disposed || version != _revision) return;
        _cancelRetry(reset: true);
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

  void _cancelRetry({bool reset = false}) {
    _retryTimer?.cancel();
    _retryTimer = null;
    if (reset) _retryIndex = 0;
  }

  void _scheduleRetry() {
    // Si falla una escritura mientras getToken sigue pendiente, espera
    // al finally de _activate para que no haya dos activaciones simultáneas.
    if (_disposed ||
        _checking ||
        _retryTimer != null ||
        status != ProbeStatus.retrying) {
      return;
    }
    _retryTimer = Timer(retryDelays[_retryIndex - 1], () {
      _retryTimer = null;
      unawaited(_activate(ask: false));
    });
  }

  String? _sdkCode(Object error) {
    final code = switch (error) {
      FirebaseException e => e.code,
      PlatformException e => e.code,
      _ => null,
    };
    return code?.toLowerCase().replaceAll('_', '-');
  }

  bool _isRetryable(Object error) {
    if (error is TimeoutException || error is _EmptyPushToken) return true;
    if (error is ApiError) {
      final code = error.status;
      return code == null || code == 408 || code == 429 || code >= 500;
    }
    // FlutterFire puede envolver SERVICE_NOT_AVAILABLE como "unknown".
    // No reintentar indefinidamente errores permanentes de configuración.
    return const {
      'unknown',
      'internal',
      'internal-error',
      'unavailable',
      'service-not-available',
      'network-request-failed',
      'deadline-exceeded',
      'too-many-requests',
    }.contains(_sdkCode(error));
  }

  void _fail(String step, Object error) {
    if (_disposed) return;
    final code = error is ApiError ? error.status : null;
    developer.log(
      'No se pudo $step (${error.runtimeType}, HTTP ${code ?? "—"}).',
      name: 'AulaFamilias',
    );
    token = null;
    final retryable = step != 'recibir el aviso' && _isRetryable(error);
    if (retryable && status == ProbeStatus.retrying) return;
    if (retryable && _retryIndex < retryDelays.length) {
      final delay = retryDelays[_retryIndex++];
      status = ProbeStatus.retrying;
      problem = 'No se pudo $step. Reintentaremos en '
          '${delay.inSeconds} segundos.';
      _scheduleRetry();
    } else {
      _cancelRetry();
      problem = code == 412
          ? 'Cierra sesión y vuelve a ingresar para vincular este celular.'
          : 'No se pudo $step. Reintenta.';
      status = ProbeStatus.failed;
    }
    changed();
  }

  void dispose() {
    _disposed = true;
    _cancelRetry();
    _tokens?.cancel();
    _messages?.cancel();
    token = null;
    lastMessage = null;
  }
}
