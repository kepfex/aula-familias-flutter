import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';

import '../../core/network/api_client.dart';

enum PushStage {
  firebase('INICIO'),
  permission('PERMISO'),
  token('REGISTRO'),
  linking('VINCULO'),
  messages('AVISOS'),
  tokenRefresh('RENOVACION');

  const PushStage(this.id);
  final String id;
}

class EmptyPushToken implements Exception {
  const EmptyPushToken();
}

String? pushSdkCode(Object error) {
  final code = switch (error) {
    FirebaseException e => e.code,
    PlatformException e => e.code,
    _ => null,
  };
  return code?.toLowerCase().replaceAll('_', '-');
}

/// Solo códigos propios y mensajes seguros, nunca el contenido de la excepción.
class PushDiagnostic {
  final PushStage stage;
  final String category;
  final String message;
  final String guidance;
  final bool offerRetry;

  const PushDiagnostic(
    this.stage,
    this.category,
    this.message,
    this.guidance, {
    this.offerRetry = true,
  });

  String get code => 'AF-${stage.id}-$category';

  factory PushDiagnostic.fromFailure(PushStage stage, Object error) {
    PushDiagnostic issue(
      String category,
      String message,
      String guidance, {
      bool offerRetry = true,
    }) => PushDiagnostic(
      stage,
      category,
      message,
      guidance,
      offerRetry: offerRetry,
    );

    if (error is ApiError) {
      final status = error.status;
      if (status == 401 || status == 412) {
        return issue(
          status == 401 ? 'SESION' : 'ALTA',
          'No se pudo confirmar tu sesión para este celular.',
          'Cierra sesión y vuelve a ingresar para vincular este celular.',
          offerRetry: false,
        );
      }
      if (status == 403) {
        return issue(
          'ACCESO',
          'Tu cuenta no tiene acceso a este servicio.',
          'Comunícate con el colegio para revisar tu cuenta.',
          offerRetry: false,
        );
      }
      if (status == 409 || status == 422) {
        return issue(
          'DATOS',
          'El colegio no pudo confirmar la vinculación de este celular.',
          'Si el problema continúa, comunica el código de soporte al colegio.',
        );
      }
      if (status == 429 || status == 408 || (status != null && status >= 500)) {
        return issue(
          'SERVICIO',
          'El servicio del colegio no está disponible en este momento.',
          'Intenta nuevamente más tarde.',
        );
      }
      switch (error.failure) {
        case ApiFailure.network:
          return issue(
            'RED',
            'No se pudo conectar con el colegio.',
            'Comprueba tu Wi-Fi o datos móviles e inténtalo otra vez.',
          );
        case ApiFailure.timeout:
          return issue(
            'ESPERA',
            'El colegio tardó demasiado en responder.',
            'Comprueba tu conexión e inténtalo de nuevo.',
          );
        case ApiFailure.invalidResponse:
          return issue(
            'RESPUESTA',
            'No se pudo verificar la respuesta del colegio.',
            'Si vuelve a ocurrir, comunica el código de soporte al colegio.',
          );
        case null:
          return issue(
            'SERVICIO',
            'No se pudo confirmar el registro del celular con el colegio.',
            'Revisa tu conexión o consulta al colegio si el problema continúa.',
          );
      }
    }

    if (stage == PushStage.permission) {
      return issue(
        'CONSULTA',
        'No se pudo comprobar el permiso de notificaciones.',
        'En Ajustes de Android, revisa los permisos de Aula Familias.',
      );
    }
    if (stage == PushStage.messages) {
      return issue(
        'RECEPCION',
        'No se pudo comprobar la recepción de avisos en la aplicación.',
        'Reintenta. Este error no confirma que se haya perdido la vinculación.',
      );
    }
    if (error is TimeoutException) {
      return issue(
        'ESPERA',
        'La comprobación de las notificaciones tardó demasiado.',
        'Revisa tu conexión a Internet e inténtalo otra vez.',
      );
    }
    if (pushSdkCode(error) == 'network-request-failed') {
      return issue(
        'RED',
        'No se pudo conectar con el servicio de notificaciones.',
        'Comprueba tu Wi-Fi o datos móviles e inténtalo de nuevo.',
      );
    }
    if (error is EmptyPushToken ||
        const {
          'unknown',
          'internal',
          'internal-error',
          'unavailable',
          'service-not-available',
          'deadline-exceeded',
          'too-many-requests',
        }.contains(pushSdkCode(error))) {
      return issue(
        'TEMPORAL',
        'El servicio de notificaciones no pudo completar la comprobación.',
        'Comprueba Internet y que los Servicios de Google Play estén actualizados.',
      );
    }
    return switch (stage) {
      PushStage.linking => issue(
        'REGISTRO',
        'No se pudo confirmar el registro con el colegio.',
        'Reintenta o comunica el código de soporte al colegio.',
      ),
      _ => issue(
        'CONFIG',
        'No se pudo preparar el servicio de notificaciones.',
        'Revisa los Servicios de Google Play y consulta al colegio si continúa.',
      ),
    };
  }
}
