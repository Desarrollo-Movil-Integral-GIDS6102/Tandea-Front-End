import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/tandas/domain/entities/seguimiento_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/domain/entities/unirse_tanda_result.dart';
import 'package:tandea/features/tandas/domain/usecases/unirse_tanda_usecase.dart';

/// Contrato abstracto del repositorio de tandas en la capa de dominio.
abstract class TandasRepository {
  Future<Result<List<TandaEntity>>> getTandas();
  Future<Result<List<TandaEntity>>> getMisTandas({required String rol});
  Future<Result<TandaEntity>> getTandaById(String id);
  Future<Result<TandaEntity>> createTanda(Map<String, dynamic> tandaData);
  Future<Result<TandaEntity>> getTandaByInviteCode(String inviteCode);
  Future<Result<UnirseTandaResult>> joinTanda(JoinTandaParams params);

  /// Estado de pago de cada turno en la vuelta actual (`GET /tandas/:id/seguimiento`).
  Future<Result<SeguimientoTanda>> getSeguimiento(String idTanda);

  /// Pasa la tanda de PENDIENTE a ACTIVA (solo organizador).
  Future<Result<TandaEntity>> iniciarTanda(String id);

  /// Actualiza únicamente datos informativos no sensibles (nombre y descripción).
  Future<Result<TandaEntity>> actualizarTanda(
    String id, {
    required String nombre,
    String? descripcion,
  }) =>
      getTandaById(id);

  /// Cierra el turno #0 (número muerto) una vez que todos han pagado su cuota al fondo.
  Future<Result<void>> cerrarNumeroMuerto(String id) async => const Success(null);

  /// Libera los números del usuario y lo saca de la tanda mientras siga PENDIENTE.
  Future<Result<int>> salirDeTanda(String id) async => const Success(0);

  /// Libera un número específico del usuario autenticado mientras la tanda esté PENDIENTE.
  /// Retorna la cantidad de números que aún conserva en esa tanda.
  Future<Result<int>> liberarNumero(String idTanda, int idNumber) async => const Success(0);
}


