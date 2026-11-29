import 'package:flutter/foundation.dart';
import 'package:tandea/core/services/app_sync_bus.dart';
import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/entregas/domain/entities/entrega_entity.dart';
import 'package:tandea/features/entregas/domain/repositories/entrega_repository.dart';
import 'package:tandea/features/pagos/domain/entities/comprobante_archivo.dart';

/// Estado de las pantallas Registrar entrega y Confirmar recepción.
class EntregaProvider extends ChangeNotifier {
  final EntregaRepository entregaRepository;

  EntregaProvider({required this.entregaRepository});

  EntregaEntity? _entrega;
  List<EntregaEntity> _historialNumero = const [];
  ComprobanteArchivo? _evidencia;
  bool _cargando = false;
  bool _enviando = false;
  String? _errorMessage;

  EntregaEntity? get entrega => _entrega;
  List<EntregaEntity> get historialNumero => _historialNumero;
  ComprobanteArchivo? get evidencia => _evidencia;
  bool get cargando => _cargando;
  bool get enviando => _enviando;
  String? get errorMessage => _errorMessage;

  void seleccionarEvidencia(ComprobanteArchivo? evidencia) {
    _evidencia = evidencia;
    notifyListeners();
  }

  Future<void> cargar(int idPayout) async {
    _cargando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await entregaRepository.obtener(idPayout);
    await result.when(
      success: (data) async {
        _entrega = data;
        if (data.idNumber != null) {
          final hist = await entregaRepository.obtenerHistorialNumero(data.idNumber!);
          hist.when(success: (items) => _historialNumero = items, failure: (_) {});
        }
      },
      failure: (failure) async => _errorMessage = failure.message,
    );
    _cargando = false;
    notifyListeners();
  }

  Future<void> cargarHistorialNumero(int idNumber) async {
    final hist = await entregaRepository.obtenerHistorialNumero(idNumber);
    hist.when(
      success: (items) {
        _historialNumero = items;
        notifyListeners();
      },
      failure: (_) {},
    );
  }

  Future<bool> registrar({
    required int idNumber,
    required double transferencia,
    required double efectivo,
    bool evidenciaOpcional = false,
  }) async {
    final evidencia = _evidencia;
    if (!evidenciaOpcional && evidencia == null) return false;
    return _enviar(() => entregaRepository.registrar(
          idNumber: idNumber,
          transferencia: transferencia,
          efectivo: efectivo,
          evidencia: evidencia,
        ));
  }

  Future<bool> confirmar(int idPayout) => _enviar(() => entregaRepository.confirmar(idPayout));

  Future<bool> rechazar(int idPayout, String motivo) =>
      _enviar(() => entregaRepository.rechazar(idPayout, motivo));

  Future<bool> reportarProblema(int idPayout, String motivo) =>
      _enviar(() => entregaRepository.reportarProblema(idPayout, motivo));

  Future<bool> _enviar<T>(Future<Result<T>> Function() accion) async {
    if (_enviando) return false;
    _enviando = true;
    _errorMessage = null;
    notifyListeners();

    final result = await accion();
    final ok = result.when(
      success: (data) {
        if (data is EntregaEntity) _entrega = data;
        AppSyncBus.instance.notificarCambio();
        return true;
      },
      failure: (failure) {
        _errorMessage = failure.message;
        return false;
      },
    );
    _enviando = false;
    notifyListeners();
    return ok;
  }
}
