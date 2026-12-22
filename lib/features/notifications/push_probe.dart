import 'dart:async';
import 'dart:developer' as developer;

import '../../core/network/api_client.dart';
import 'push_diagnostic.dart';

abstract interface class PushGateway {
  Future<void> initialize();
  Future<bool> alreadyAllowed();
  Future<bool> allowNotifications();
  Future<String?> registrationToken();
  Stream<String> get tokens;
  Stream<String> get messages;
}

enum ProbeStatus { idle, activating, retrying, denied, ready, failed }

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
  PushDiagnostic? diagnostic;
  int? retryAfterSeconds;
  String? get problem {
    final issue = diagnostic;
    if (issue == null) return null;
    final delay = retryAfterSeconds;
    return '${issue.message} ${issue.guidance}'
        '${delay == null ? '' : ' Reintentaremos en $delay segundos.'}';
  }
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
    _clearDiagnostic();
    status = ProbeStatus.activating;
    changed();
    var step = PushStage.firebase;
    try {
      await gateway.initialize().timeout(const Duration(seconds: 15));
      if (_disposed) return;
      step = PushStage.permission;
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
      }, onError: (Object e) => _fail(PushStage.messages, e));
      _tokens ??= gateway.tokens.listen((value) {
        if (!_disposed && _allowed && value.isNotEmpty) {
          unawaited(_sync(value, ProbeStatus.ready));
        }
      }, onError: (Object e) => _fail(PushStage.tokenRefresh, e));
      final start = _revision;
      step = PushStage.token;
      final value = await gateway.registrationToken().timeout(
        const Duration(seconds: 20),
      );
      if (_disposed) return;
      if (_revision != start) {
        await _writes;
      } else if (value != null && value.isNotEmpty) {
        await _sync(value, ProbeStatus.ready);
      } else {
        throw const EmptyPushToken();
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
    _clearDiagnostic();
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
        _clearDiagnostic();
        changed();
      } catch (e) {
        if (version == _revision) _fail(PushStage.linking, e);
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

  void _clearDiagnostic() {
    diagnostic = null;
    retryAfterSeconds = null;
  }

  bool _isRetryable(Object error) {
    if (error is TimeoutException || error is EmptyPushToken) return true;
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
    }.contains(pushSdkCode(error));
  }

  void _fail(PushStage step, Object error) {
    if (_disposed) return;
    final issue = PushDiagnostic.fromFailure(step, error);
    developer.log(
      'Diagnóstico de notificaciones: ${issue.code}',
      name: 'AulaFamilias',
    );
    token = null;
    final retryable = step != PushStage.messages && _isRetryable(error);
    if (retryable && status == ProbeStatus.retrying) return;
    diagnostic = issue;
    if (retryable && _retryIndex < retryDelays.length) {
      final delay = retryDelays[_retryIndex++];
      status = ProbeStatus.retrying;
      retryAfterSeconds = delay.inSeconds;
      _scheduleRetry();
    } else {
      _cancelRetry();
      retryAfterSeconds = null;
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
    _clearDiagnostic();
  }
}
