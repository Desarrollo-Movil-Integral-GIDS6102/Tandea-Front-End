import 'package:equatable/equatable.dart';
import 'package:tandea/features/tandas/domain/entities/numero_tanda.dart';

/// Indicador del estado de pago de la tanda para el usuario.
enum IndicadorPago {
  alDia,
  pendiente;

  String get label => this == IndicadorPago.alDia ? 'Al día' : 'Pendiente';
  bool get esAlDia => this == IndicadorPago.alDia;
  bool get esPendiente => this == IndicadorPago.pendiente;
}

/// Entidad pura del dominio que representa una tanda de ahorro rotativo.
class TandaEntity extends Equatable {
  final String id;
  final String nombre;
  final String? descripcion;
  final double monto;
  final int totalParticipantes;
  final int? numRounds;
  final String periodo;
  final String estado;
  final String? inviteCode;
  final String? startDate;

  /// Fecha del último turno; incluye el periodo extra del número muerto.
  final String? endDate;
  final int? graceDays;
  final bool? hasDeadNumber;
  final int? idTandaType;
  final IndicadorPago indicadorPago;
  final String? rolUsuario;

  /// `id_number` del turno del usuario en esta tanda (null si no participa).
  final int? idNumberUsuario;

  /// Número visible del turno del usuario (`number_value`).
  final int? numeroTurnoUsuario;

  /// Número que se está cobrando actualmente en la tanda (`turnoVigenteNumero`).
  final int? turnoVigenteNumero;
  final int? turnoVigenteIdUser;

  /// `true` si hoy es el turno de cobro de este usuario en esta tanda.
  final bool exentoPorCobroUsuario;

  /// Números apartados de la tanda (solo viene en el detalle).
  final List<NumeroTanda> numeros;

  /// Números del usuario autenticado (solo viene en el detalle).
  final List<NumeroTanda> misNumeros;

  /// Números libres para apartar; `null` si el backend no los envió.
  final List<int>? numerosDisponibles;

  const TandaEntity({
    required this.id,
    required this.nombre,
    required this.monto,
    required this.totalParticipantes,
    required this.periodo,
    required this.estado,
    this.descripcion,
    this.numRounds,
    this.inviteCode,
    this.startDate,
    this.endDate,
    this.graceDays,
    this.hasDeadNumber,
    this.idTandaType,
    this.indicadorPago = IndicadorPago.alDia,
    this.rolUsuario,
    this.idNumberUsuario,
    this.numeroTurnoUsuario,
    this.turnoVigenteNumero,
    this.turnoVigenteIdUser,
    this.exentoPorCobroUsuario = false,
    this.numeros = const [],
    this.misNumeros = const [],
    this.numerosDisponibles,
  });

  bool get esPendiente => estado.toUpperCase() == 'PENDIENTE';
  bool get esActiva => estado.toUpperCase() == 'ACTIVA';
  bool get esFinalizada => estado.toUpperCase() == 'FINALIZADA';
  bool get esCancelada => estado.toUpperCase() == 'CANCELADA';
  bool get puedeEditarDatos => esOrganizador && !esFinalizada && !esCancelada;

  /// tanda_type 2 = Sorteo: el sistema asigna los números al azar.
  bool get esSorteo => idTandaType == 2;
  bool get esOrganizador =>
      rolUsuario == 'DUENO' || rolUsuario == 'AMBOS' || rolUsuario == 'ADMIN_GLOBAL';

  /// Pendiente o en curso: se puede apartar número mientras quede alguno libre.
  bool get aceptaParticipantes => esPendiente || esActiva;
  bool get tieneNumerosLibres => numerosDisponibles?.isNotEmpty ?? true;
  bool get aceptaNumeros => aceptaParticipantes && tieneNumerosLibres;

  bool get esMiTurnoDeCobro =>
      exentoPorCobroUsuario || misNumeros.any((n) => n.exentoPorCobro);

  TandaEntity copyWith({
    String? id,
    String? nombre,
    String? descripcion,
    double? monto,
    int? totalParticipantes,
    int? numRounds,
    String? periodo,
    String? estado,
    String? inviteCode,
    String? startDate,
    int? graceDays,
    bool? hasDeadNumber,
    int? idTandaType,
    IndicadorPago? indicadorPago,
    String? rolUsuario,
    int? idNumberUsuario,
    int? numeroTurnoUsuario,
    int? turnoVigenteNumero,
    int? turnoVigenteIdUser,
    bool? exentoPorCobroUsuario,
  }) {
    return TandaEntity(
      id: id ?? this.id,
      nombre: nombre ?? this.nombre,
      descripcion: descripcion ?? this.descripcion,
      monto: monto ?? this.monto,
      totalParticipantes: totalParticipantes ?? this.totalParticipantes,
      numRounds: numRounds ?? this.numRounds,
      periodo: periodo ?? this.periodo,
      estado: estado ?? this.estado,
      inviteCode: inviteCode ?? this.inviteCode,
      startDate: startDate ?? this.startDate,
      endDate: endDate,
      graceDays: graceDays ?? this.graceDays,
      hasDeadNumber: hasDeadNumber ?? this.hasDeadNumber,
      idTandaType: idTandaType ?? this.idTandaType,
      indicadorPago: indicadorPago ?? this.indicadorPago,
      rolUsuario: rolUsuario ?? this.rolUsuario,
      idNumberUsuario: idNumberUsuario ?? this.idNumberUsuario,
      numeroTurnoUsuario: numeroTurnoUsuario ?? this.numeroTurnoUsuario,
      turnoVigenteNumero: turnoVigenteNumero ?? this.turnoVigenteNumero,
      turnoVigenteIdUser: turnoVigenteIdUser ?? this.turnoVigenteIdUser,
      exentoPorCobroUsuario: exentoPorCobroUsuario ?? this.exentoPorCobroUsuario,
      numeros: numeros,
      misNumeros: misNumeros,
      numerosDisponibles: numerosDisponibles,
    );
  }

  @override
  List<Object?> get props => [
        id,
        nombre,
        descripcion,
        monto,
        totalParticipantes,
        numRounds,
        periodo,
        estado,
        inviteCode,
        startDate,
        endDate,
        graceDays,
        hasDeadNumber,
        idTandaType,
        indicadorPago,
        rolUsuario,
        idNumberUsuario,
        numeroTurnoUsuario,
        turnoVigenteNumero,
        turnoVigenteIdUser,
        exentoPorCobroUsuario,
        numeros,
        misNumeros,
        numerosDisponibles,
      ];
}
