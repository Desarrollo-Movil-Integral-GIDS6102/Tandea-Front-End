import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/entregas/domain/entities/entrega_entity.dart';
import 'package:tandea/features/pagos/domain/entities/comprobante_archivo.dart';

abstract class EntregaRepository {
  /// `POST /entregas` (multipart): el organizador registra el turno vigente.
  /// Cuando cobra su propio turno, [evidencia] es opcional y se auto-confirma.
  Future<Result<EntregaEntity>> registrar({
    required int idNumber,
    required double transferencia,
    required double efectivo,
    ComprobanteArchivo? evidencia,
  });

  Future<Result<EntregaEntity>> obtener(int idPayout);

  /// `PATCH /entregas/:id/confirmar`: quien cobra confirma y se cierra el turno.
  Future<Result<EntregaEntity>> confirmar(int idPayout);

  /// `PATCH /entregas/:id/rechazar`: receptor u organizador rechaza la entrega conservando el historial para subir un nuevo comprobante.
  Future<Result<EntregaEntity>> rechazar(int idPayout, String motivo) =>
      obtener(idPayout);

  /// `GET /entregas/numero/:idNumber/historial`: historial de comprobantes de entrega del turno.
  Future<Result<List<EntregaEntity>>> obtenerHistorialNumero(int idNumber) async =>
      const Success([]);

  Future<Result<void>> reportarProblema(int idPayout, String motivo);
}
