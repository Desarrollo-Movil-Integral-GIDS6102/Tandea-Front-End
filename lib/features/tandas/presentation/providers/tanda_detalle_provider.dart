import 'package:flutter/foundation.dart';
import 'package:tandea/core/services/app_sync_bus.dart';
import 'package:tandea/features/tandas/domain/entities/calendario_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/seguimiento_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/domain/repositories/calendario_tanda_repository.dart';
import 'package:tandea/features/tandas/domain/repositories/tandas_repository.dart';

/// Estado de la pantalla Detalle de tanda (`GET /tandas/:id`, calendario y seguimiento).
/// Suscrito a [AppSyncBus] para refrescarse en vivo sin recargas manuales.
class TandaDetalleProvider extends ChangeNotifier {
  final TandasRepository tandasRepository;
  final CalendarioTandaRepository? calendarioRepository;

  TandaDetalleProvider({
    required this.tandasRepository,
    this.calendarioRepository,
  }) {
    AppSyncBus.instance.addListener(_alSincronizar);
  }

  String? _idActual;
  TandaEntity? _tanda;
  CalendarioTanda? _calendario;
  SeguimientoTanda? _seguimiento;
  bool _cargando = false;
  bool _iniciando = false;
  bool _editando = false;
  bool _disposed = false;
  String? _errorMessage;

  TandaEntity? get tanda => _tanda;
  CalendarioTanda? get calendario =>
      _calendario ?? (_tanda != null ? CalendarioTanda.desdeTanda(_tanda!) : null);
  SeguimientoTanda? get seguimiento => _seguimiento;
  bool get cargando => _cargando;
  bool get iniciando => _iniciando;
  bool get editando => _editando;
  String? get errorMessage => _errorMessage;

  void _alSincronizar() {
    final id = _idActual;
    if (id != null && !_cargando && !_disposed) {
      cargar(id, silencioso: true);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    AppSyncBus.instance.removeListener(_alSincronizar);
    super.dispose();
  }

  Future<void> cargar(String id, {bool silencioso = false}) async {
    _idActual = id;
    if (!silencioso) {
      _cargando = true;
      _errorMessage = null;
      notifyListeners();
    }

    final result = await tandasRepository.getTandaById(id);
    if (_disposed) return;

    await result.when(
      success: (data) async {
        _tanda = data;
        if (calendarioRepository != null) {
          final calResult = await calendarioRepository!.getCalendario(id);
          calResult.when(
            success: (cal) => _calendario = cal,
            failure: (_) => _calendario = CalendarioTanda.desdeTanda(data),
          );
        } else {
          _calendario = CalendarioTanda.desdeTanda(data);
        }
        if (data.esOrganizador && data.esActiva) {
          final segResult = await tandasRepository.getSeguimiento(id);
          segResult.when(
            success: (seg) => _seguimiento = seg,
            failure: (_) {},
          );
        } else {
          _seguimiento = null;
        }
      },
      failure: (failure) async {
        if (!silencioso) {
          _errorMessage = failure.message;
        }
      },
    );
    if (_disposed) return;
    _cargando = false;
    notifyListeners();
  }

  /// El organizador inicia la tanda; desde ese momento se habilitan los pagos.
  Future<bool> iniciar() async {
    final actual = _tanda;
    if (actual == null || _iniciando) return false;

    _iniciando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await tandasRepository.iniciarTanda(actual.id);
    final ok = result.when(
      success: (_) => true,
      failure: (failure) {
        _errorMessage = failure.message;
        return false;
      },
    );
    _iniciando = false;
    if (ok) {
      await cargar(actual.id);
      AppSyncBus.instance.notificarCambio(idTanda: actual.id);
    } else {
      notifyListeners();
    }
    return ok;
  }

  /// Edita solo el nombre y la descripción de la tanda sin tocar reglas financieras.
  Future<bool> editarDetalles({
    required String nombre,
    String? descripcion,
  }) async {
    final actual = _tanda;
    if (actual == null || _editando) return false;

    _editando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await tandasRepository.actualizarTanda(
      actual.id,
      nombre: nombre,
      descripcion: descripcion,
    );
    final ok = result.when(
      success: (_) => true,
      failure: (failure) {
        _errorMessage = failure.message;
        return false;
      },
    );
    _editando = false;
    if (ok) {
      await cargar(actual.id);
      AppSyncBus.instance.notificarCambio(idTanda: actual.id);
    } else {
      notifyListeners();
    }
    return ok;
  }

  /// Cierra el turno #0 (número muerto) cuando todos los participantes pagaron su cuota al fondo.
  Future<bool> cerrarNumeroMuerto() async {
    final actual = _tanda;
    if (actual == null || _iniciando) return false;

    _iniciando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await tandasRepository.cerrarNumeroMuerto(actual.id);
    final ok = result.when(
      success: (_) => true,
      failure: (failure) {
        _errorMessage = failure.message;
        return false;
      },
    );
    _iniciando = false;
    if (ok) {
      await cargar(actual.id);
      AppSyncBus.instance.notificarCambio(idTanda: actual.id);
    } else {
      notifyListeners();
    }
    return ok;
  }

  /// Libera los números del usuario y lo saca de la tanda mientras siga en estado PENDIENTE.
  Future<bool> salirDeTanda() async {
    final actual = _tanda;
    if (actual == null || _iniciando) return false;

    _iniciando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await tandasRepository.salirDeTanda(actual.id);
    final ok = result.when(
      success: (_) => true,
      failure: (failure) {
        _errorMessage = failure.message;
        return false;
      },
    );
    _iniciando = false;
    if (ok) {
      AppSyncBus.instance.notificarCambio(idTanda: actual.id);
      notifyListeners();
    } else {
      notifyListeners();
    }
    return ok;
  }

  /// Libera un número específico del usuario mientras la tanda esté en estado PENDIENTE.
  /// Retorna la cantidad de números restantes (o `null` si falló).
  Future<int?> liberarNumero(int idNumber) async {
    final actual = _tanda;
    if (actual == null || _iniciando) return null;

    _iniciando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await tandasRepository.liberarNumero(actual.id, idNumber);
    final restantes = result.when<int?>(
      success: (n) => n,
      failure: (failure) {
        _errorMessage = failure.message;
        return null;
      },
    );
    _iniciando = false;
    if (restantes != null) {
      AppSyncBus.instance.notificarCambio(idTanda: actual.id);
      if (restantes > 0 || actual.esOrganizador) {
        await cargar(actual.id);
      } else {
        notifyListeners();
      }
    } else {
      notifyListeners();
    }
    return restantes;
  }
}
