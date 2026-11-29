import 'package:tandea/features/tandas/domain/entities/numero_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';

/// Modelo DTO para la serialización y deserialización de tandas.
class TandaModel extends TandaEntity {
  const TandaModel({
    required super.id,
    required super.nombre,
    required super.monto,
    required super.totalParticipantes,
    required super.periodo,
    required super.estado,
    super.descripcion,
    super.numRounds,
    super.inviteCode,
    super.startDate,
    super.endDate,
    super.graceDays,
    super.hasDeadNumber,
    super.idTandaType,
    super.indicadorPago,
    super.rolUsuario,
    super.idNumberUsuario,
    super.numeroTurnoUsuario,
    super.turnoVigenteNumero,
    super.turnoVigenteIdUser,
    super.exentoPorCobroUsuario,
    super.numeros,
    super.misNumeros,
    super.numerosDisponibles,
  });

  /// El backend manda `indicadorPago: 'al_dia' | 'pendiente'` en el listado de tandas.
  static IndicadorPago _parseIndicadorPago(dynamic raw) {
    final s = raw?.toString().toLowerCase() ?? '';
    return s.contains('pendiente') || s == 'pending' || s == 'unpaid'
        ? IndicadorPago.pendiente
        : IndicadorPago.alDia;
  }

  factory TandaModel.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? json['idTanda'] ?? json['_id'] ?? '').toString();
    final estado = (json['estado'] ?? json['status'] ?? 'activa').toString();
    final indicador = _parseIndicadorPago(json['indicadorPago'] ?? json['estadoPago']);
    final miNumero = json['miNumero'];
    final misNumeros = NumeroTanda.listFromJson(json['misNumeros']);
    final exentoEnMiNumero =
        (miNumero is Map && miNumero['exentoPorCobro'] == true) ||
        json['esMiTurnoDeCobro'] == true ||
        misNumeros.any((n) => n.exentoPorCobro);

    return TandaModel(
      id: id,
      nombre: (json['nombre'] ?? json['name'] ?? '').toString(),
      descripcion: (json['descripcion'] ?? json['description'])?.toString(),
      monto: ((json['monto'] ?? json['contributionAmount'] ?? json['amount'] ?? 0) as num).toDouble(),
      totalParticipantes: ((json['totalParticipantes'] ?? json['numParticipants'] ?? json['participantesCount'] ?? 0) as num).toInt(),
      numRounds: (json['numRounds'] as num?)?.toInt(),
      periodo: (json['periodo'] ?? json['periodicity'] ?? json['period'] ?? 'quincenal').toString(),
      estado: estado,
      inviteCode: json['inviteCode']?.toString(),
      startDate: json['startDate']?.toString(),
      endDate: json['endDate']?.toString(),
      graceDays: (json['graceDays'] as num?)?.toInt(),
      hasDeadNumber: json['hasDeadNumber'] as bool?,
      idTandaType: (json['idTandaType'] as num?)?.toInt(),
      indicadorPago: indicador,
      rolUsuario: json['rolUsuario']?.toString(),
      idNumberUsuario: miNumero is Map ? (miNumero['idNumber'] as num?)?.toInt() : null,
      numeroTurnoUsuario: miNumero is Map ? (miNumero['numberValue'] as num?)?.toInt() : null,
      turnoVigenteNumero: (json['turnoVigenteNumero'] as num?)?.toInt(),
      turnoVigenteIdUser: (json['turnoVigenteIdUser'] as num?)?.toInt(),
      exentoPorCobroUsuario: exentoEnMiNumero,
      numeros: NumeroTanda.listFromJson(json['participantes']),
      misNumeros: misNumeros,
      numerosDisponibles: (json['numerosDisponibles'] as List?)
          ?.map((n) => (n as num).toInt())
          .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'nombre': nombre,
      if (descripcion != null) 'descripcion': descripcion,
      'monto': monto,
      'totalParticipantes': totalParticipantes,
      if (numRounds != null) 'numRounds': numRounds,
      'periodo': periodo,
      'estado': estado,
      if (inviteCode != null) 'inviteCode': inviteCode,
      if (startDate != null) 'startDate': startDate,
      if (graceDays != null) 'graceDays': graceDays,
      if (hasDeadNumber != null) 'hasDeadNumber': hasDeadNumber,
      if (idTandaType != null) 'idTandaType': idTandaType,
    };
  }

  TandaEntity toEntity() => this;
}
