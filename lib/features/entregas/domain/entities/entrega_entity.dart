import 'package:equatable/equatable.dart';

/// Entrega del dinero de un turno: la registra el organizador y la confirma o rechaza quien cobra.
class EntregaEntity extends Equatable {
  final int idPayout;
  final int? idNumber;
  final int numero;
  final String nombreTanda;
  final double transferencia;
  final double efectivo;
  final double total;
  final String status;
  final bool confirmada;
  final String? evidenciaUrl;
  final String? motivoRechazo;
  final DateTime? createdAt;

  const EntregaEntity({
    required this.idPayout,
    required this.numero,
    required this.nombreTanda,
    required this.transferencia,
    required this.efectivo,
    required this.total,
    required this.confirmada,
    this.idNumber,
    this.status = 'PENDIENTE',
    this.evidenciaUrl,
    this.motivoRechazo,
    this.createdAt,
  });

  bool get rechazada => status.toUpperCase() == 'RECHAZADO';
  bool get pendiente => !confirmada && !rechazada;

  factory EntregaEntity.fromJson(Map<String, dynamic> json) {
    final status = (json['status'] ?? 'PENDIENTE').toString();
    final createdAt = json['createdAt'];
    return EntregaEntity(
      idPayout: (json['idPayout'] as num).toInt(),
      idNumber: (json['idNumber'] as num?)?.toInt(),
      numero: (json['numberValue'] as num).toInt(),
      nombreTanda: (json['nombreTanda'] ?? '').toString(),
      transferencia: (json['transferAmount'] as num).toDouble(),
      efectivo: (json['cashAmount'] as num).toDouble(),
      total: (json['totalAmount'] as num).toDouble(),
      status: status,
      confirmada: status == 'CONFIRMADO',
      evidenciaUrl: json['evidenceUrl'] as String?,
      motivoRechazo: json['rejectionReason'] as String?,
      createdAt: createdAt == null ? null : DateTime.tryParse(createdAt.toString()),
    );
  }

  @override
  List<Object?> get props => [
        idPayout,
        idNumber,
        numero,
        nombreTanda,
        transferencia,
        efectivo,
        total,
        status,
        confirmada,
        evidenciaUrl,
        motivoRechazo,
        createdAt,
      ];
}
