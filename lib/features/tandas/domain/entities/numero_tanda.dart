import 'package:equatable/equatable.dart';

/// Número (turno) apartado dentro de una tanda.
class NumeroTanda extends Equatable {
  /// `id_number`: lo que espera el backend para registrar un pago.
  final int idNumber;
  final int numberValue;
  final int roundNumber;
  final bool isDeadNumber;
  final String? userName;

  /// Pago vigente del número: `PENDIENTE`, `CONFIRMADO`, `RECHAZADO` o null si falta pagar.
  final String? estadoPago;

  /// ID del pago activo del turno vigente (`PENDIENTE` o `CONFIRMADO`), si existe.
  final int? idPayment;

  /// `true` cuando es el turno de cobro del dueño de este número (ninguno de sus números paga en este turno).
  final bool exentoPorCobro;

  /// Último pago rechazado en el turno vigente (para mostrar el motivo y permitir subir un nuevo comprobante).
  final int? idUltimoPagoRechazado;
  final String? motivoRechazoPago;

  /// Estado del turno: `PENDIENTE`, `ENTREGA_PENDIENTE_CONFIRMACION` o `ENTREGADO`.
  final String status;

  /// Entrega activa del dinero de este turno, si ya se registró.
  final int? idPayout;

  /// Última entrega rechazada de este turno (si receptor u organizador la rechazó para subir otro comprobante).
  final int? idUltimaEntregaRechazada;
  final String? motivoRechazoEntrega;

  const NumeroTanda({
    required this.idNumber,
    required this.numberValue,
    this.roundNumber = 1,
    this.isDeadNumber = false,
    this.userName,
    this.estadoPago,
    this.idPayment,
    this.exentoPorCobro = false,
    this.idUltimoPagoRechazado,
    this.motivoRechazoPago,
    this.status = 'PENDIENTE',
    this.idPayout,
    this.idUltimaEntregaRechazada,
    this.motivoRechazoEntrega,
  });

  bool get pagoEnRevision => estadoPago == 'PENDIENTE';
  bool get pagoConfirmado => estadoPago == 'CONFIRMADO';
  bool get pagoRechazado =>
      estadoPago == 'RECHAZADO' ||
      (estadoPago == null && (motivoRechazoPago?.isNotEmpty ?? false));
  bool get entregaPorConfirmar => status == 'ENTREGA_PENDIENTE_CONFIRMACION';
  bool get entregado => status == 'ENTREGADO';
  bool get tieneEntregaRechazada =>
      !entregaPorConfirmar && !entregado && (motivoRechazoEntrega?.isNotEmpty ?? false);

  factory NumeroTanda.fromJson(Map<String, dynamic> json) {
    return NumeroTanda(
      idNumber: (json['idNumber'] as num).toInt(),
      numberValue: (json['numberValue'] as num).toInt(),
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 1,
      isDeadNumber: json['isDeadNumber'] as bool? ?? false,
      userName: json['userName'] as String?,
      estadoPago: json['estadoPago'] as String?,
      idPayment: (json['idPayment'] as num?)?.toInt(),
      exentoPorCobro: json['exentoPorCobro'] as bool? ?? false,
      idUltimoPagoRechazado: (json['idUltimoPagoRechazado'] as num?)?.toInt(),
      motivoRechazoPago: json['motivoRechazoPago'] as String?,
      status: json['status'] as String? ?? 'PENDIENTE',
      idPayout: (json['idPayout'] as num?)?.toInt(),
      idUltimaEntregaRechazada: (json['idUltimaEntregaRechazada'] as num?)?.toInt(),
      motivoRechazoEntrega: json['motivoRechazoEntrega'] as String?,
    );
  }

  static List<NumeroTanda> listFromJson(dynamic raw) => raw is List
      ? raw.whereType<Map<String, dynamic>>().map(NumeroTanda.fromJson).toList()
      : const [];

  @override
  List<Object?> get props => [
        idNumber,
        numberValue,
        roundNumber,
        isDeadNumber,
        userName,
        estadoPago,
        idPayment,
        exentoPorCobro,
        idUltimoPagoRechazado,
        motivoRechazoPago,
        status,
        idPayout,
        idUltimaEntregaRechazada,
        motivoRechazoEntrega,
      ];
}
