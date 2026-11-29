import 'package:flutter/foundation.dart';

/// Bus reactivo global para sincronizar automáticamente todas las pantallas
/// (`Mis Tandas`, `Detalle`, `Seguimiento`, `Historial`) cuando ocurre cualquier cambio
/// en tandas, pagos o entregas, sin requerir recargas manuales.
class AppSyncBus extends ChangeNotifier {
  AppSyncBus._();

  static final AppSyncBus instance = AppSyncBus._();

  int _version = 0;
  String? _ultimaTandaId;

  int get version => _version;
  String? get ultimaTandaId => _ultimaTandaId;

  /// Notifica a todos los providers suscritos que hubo un cambio en el servidor.
  void notificarCambio({String? idTanda}) {
    _version++;
    _ultimaTandaId = idTanda;
    notifyListeners();
  }
}
