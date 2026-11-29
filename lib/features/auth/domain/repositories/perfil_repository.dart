import 'package:equatable/equatable.dart';
import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/auth/domain/entities/user_entity.dart';

/// Tanda que aún no ha concluido y bloquea temporalmente la baja lógica del perfil.
class TandaPendienteEliminacion extends Equatable {
  final int idTanda;
  final String nombre;
  final String status;
  final String rol;

  const TandaPendienteEliminacion({
    required this.idTanda,
    required this.nombre,
    required this.status,
    required this.rol,
  });

  factory TandaPendienteEliminacion.fromJson(Map<String, dynamic> json) {
    return TandaPendienteEliminacion(
      idTanda: (json['idTanda'] as num?)?.toInt() ?? 0,
      nombre: (json['name'] ?? json['nombre'] ?? 'Tanda').toString(),
      status: (json['status'] ?? 'ACTIVA').toString(),
      rol: (json['rol'] ?? 'participante').toString(),
    );
  }

  @override
  List<Object?> get props => [idTanda, nombre, status, rol];
}

/// Estado de elegibilidad para eliminar la cuenta de forma lógica (retención de 30 días).
class EstadoEliminacionCuenta extends Equatable {
  final bool puedeEliminar;
  final int diasRetencion;
  final List<TandaPendienteEliminacion> tandasPendientes;

  const EstadoEliminacionCuenta({
    required this.puedeEliminar,
    this.diasRetencion = 30,
    this.tandasPendientes = const [],
  });

  factory EstadoEliminacionCuenta.fromJson(Map<String, dynamic> json) {
    final rawLista = json['tandasPendientes'];
    final pendientes = (rawLista is List ? rawLista : const <dynamic>[])
        .whereType<Map<String, dynamic>>()
        .map(TandaPendienteEliminacion.fromJson)
        .toList();
    return EstadoEliminacionCuenta(
      puedeEliminar: json['puedeEliminar'] == true,
      diasRetencion: (json['diasRetencion'] as num?)?.toInt() ?? 30,
      tandasPendientes: pendientes,
    );
  }

  @override
  List<Object?> get props => [puedeEliminar, diasRetencion, tandasPendientes];
}

/// Perfil del usuario autenticado y cambio de contraseña con código por correo.
abstract class PerfilRepository {
  Future<Result<UserEntity>> obtenerPerfil();

  /// Solo nombre, apellido, edad y género; el correo no se puede cambiar.
  Future<Result<UserEntity>> actualizarPerfil({
    required String nombre,
    required String apellido,
    int? edad,
    String? genero,
  });

  /// Envía al correo del usuario un código de 6 dígitos. Devuelve el mensaje del backend.
  Future<Result<String>> solicitarCodigoPassword();

  Future<Result<String>> cambiarPassword({
    required String codigo,
    required String nuevaPassword,
  });

  /// Verifica si el usuario tiene tandas pendientes o en curso antes de permitir la baja lógica.
  Future<Result<EstadoEliminacionCuenta>> verificarEliminacionCuenta();

  /// Baja lógica de la cuenta con retención de 30 días (pide su contraseña).
  Future<Result<String>> eliminarCuenta(String password);

  /// Olvidé mi contraseña (sin sesión): envía el código al correo si está registrado.
  Future<Result<String>> recuperarPassword(String email);

  Future<Result<String>> restablecerPassword({
    required String email,
    required String codigo,
    required String nuevaPassword,
  });
}
