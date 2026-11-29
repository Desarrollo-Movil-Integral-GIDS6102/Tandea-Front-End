import 'package:flutter/foundation.dart';
import 'package:tandea/features/tandas/domain/entities/calendario_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/domain/repositories/calendario_tanda_repository.dart';
import 'package:tandea/features/tandas/domain/repositories/tandas_repository.dart';

/// Estado de la pantalla Detalle de tanda (`GET /tandas/:id` y `GET /tandas/:id/calendario`).
class TandaDetalleProvider extends ChangeNotifier {
  final TandasRepository tandasRepository;
  final CalendarioTandaRepository? calendarioRepository;

  TandaDetalleProvider({
    required this.tandasRepository,
    this.calendarioRepository,
  });

  TandaEntity? _tanda;
  CalendarioTanda? _calendario;
  bool _cargando = false;
  bool _iniciando = false;
  bool _editando = false;
  String? _errorMessage;

  TandaEntity? get tanda => _tanda;
  CalendarioTanda? get calendario =>
      _calendario ?? (_tanda != null ? CalendarioTanda.desdeTanda(_tanda!) : null);
  bool get cargando => _cargando;
  bool get iniciando => _iniciando;
  bool get editando => _editando;
  String? get errorMessage => _errorMessage;

  Future<void> cargar(String id) async {
    _cargando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await tandasRepository.getTandaById(id);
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
      },
      failure: (failure) async {
        _errorMessage = failure.message;
      },
    );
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
    } else {
      notifyListeners();
    }
    return ok;
  }
}
