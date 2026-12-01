import 'package:flutter/foundation.dart';
import 'package:tandea/core/errors/failures.dart';
import 'package:tandea/core/utils/jwt_payload.dart';
import 'package:tandea/features/auth/domain/entities/user_entity.dart';
import 'package:tandea/features/auth/domain/entities/user_role.dart';
import 'package:tandea/features/auth/domain/repositories/auth_repository.dart';
import 'package:tandea/features/auth/presentation/providers/auth_session_provider.dart';

/// Estados explícitos de autenticación solicitados para la aplicación.
enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  error,
}

/// Mantenido para compatibilidad con código existente que use EstadoCarga
enum EstadoCarga { inicial, cargando, exito, error }

/// Proveedor de estado para la gestión del flujo de autenticación de usuarios.
class AuthProvider extends ChangeNotifier {
  final AuthRepository authRepository;
  final AuthSessionProvider? sessionProvider;
  final Future<void> Function()? onBeforeLogout;

  AuthStatus _status = AuthStatus.initial;
  UserEntity? _currentUser;
  String? _errorMessage;
  Map<String, String> _fieldErrors = const {};

  AuthProvider({
    required this.authRepository,
    this.sessionProvider,
    this.onBeforeLogout,
  });

  // ===================== ESTADOS SOLICITADOS =====================

  /// Estado actual del flujo de autenticación (loading, error, authenticated, etc.)
  AuthStatus get status => _status;

  /// Indica si hay una operación en proceso (estado loading)
  bool get isLoading => _status == AuthStatus.loading;

  /// Indica si ocurrió un error en la última operación (estado error)
  bool get isError => _status == AuthStatus.error;

  /// Indica si el usuario está autenticado válidamente (estado authenticated)
  bool get isAuthenticated =>
      _status == AuthStatus.authenticated && _currentUser != null;

  /// Indica si el estado es inicial
  bool get isInitial => _status == AuthStatus.initial;

  /// Indica si el usuario no tiene sesión activa
  bool get isUnauthenticated => _status == AuthStatus.unauthenticated;

  /// Compatibilidad con EstadoCarga previo
  EstadoCarga get estado => switch (_status) {
        AuthStatus.initial => EstadoCarga.inicial,
        AuthStatus.loading => EstadoCarga.cargando,
        AuthStatus.authenticated => EstadoCarga.exito,
        AuthStatus.unauthenticated => EstadoCarga.inicial,
        AuthStatus.error => EstadoCarga.error,
      };

  UserEntity? get currentUser => _currentUser;
  String? get errorMessage => _errorMessage;

  /// Errores del backend por campo del registro (`email`, `password`, `name`, `lastName`, `age`).
  Map<String, String> get fieldErrors => _fieldErrors;

  /// Mensaje para el registro según la respuesta del backend.
  static String mensajeErrorRegistro(Failure failure) {
    if (failure is ServerFailure) {
      if (failure.statusCode == 409) {
        return 'El correo electrónico ingresado ya está registrado. Intenta iniciar sesión.';
      }
      if (failure.statusCode == 422 && failure.fieldErrors.isNotEmpty) {
        return 'Revisa los campos marcados en rojo.';
      }
    }
    return failure.message;
  }

  /// Quita el error del backend de un campo cuando el usuario lo corrige.
  void limpiarErrorCampo(String campo) {
    if (!_fieldErrors.containsKey(campo)) {
      return;
    }
    _fieldErrors = Map.of(_fieldErrors)..remove(campo);
    notifyListeners();
  }

  // ===================== ACCIONES DE AUTENTICACIÓN =====================

  /// Inicia sesión con correo y contraseña.
  /// Cambia a loading -> authenticated (éxito) o error (fallo).
  Future<bool> login(String email, String password) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    notifyListeners();

    final result = await authRepository.login(
      email: email.trim(),
      password: password,
    );

    return result.when(
      success: (user) {
        _currentUser = user;
        _status = AuthStatus.authenticated;
        _errorMessage = null;

        _syncSession(user);

        notifyListeners();
        return true;
      },
      failure: (failure) {
        _errorMessage = failure.message;
        _status = AuthStatus.error;
        notifyListeners();
        return false;
      },
    );
  }

  /// Registra un nuevo usuario en la plataforma.
  /// Cambia a loading -> authenticated (éxito) o error (fallo).
  Future<bool> register({
    required String email,
    required String password,
    String? nombre,
    String? apellido,
    int? edad,
    String? genero,
  }) async {
    _status = AuthStatus.loading;
    _errorMessage = null;
    _fieldErrors = const {};
    notifyListeners();

    final result = await authRepository.register(
      email: email.trim(),
      password: password,
      nombre: nombre,
      apellido: apellido,
      edad: edad,
      genero: genero,
    );

    return result.when(
      success: (user) {
        _currentUser = user;
        _status = AuthStatus.authenticated;
        _errorMessage = null;

        _syncSession(user);

        notifyListeners();
        return true;
      },
      failure: (failure) {
        _errorMessage = mensajeErrorRegistro(failure);
        _fieldErrors = failure is ServerFailure ? failure.fieldErrors : const {};
        _status = AuthStatus.error;
        notifyListeners();
        return false;
      },
    );
  }

  /// Restaura la sesión guardada en el dispositivo al abrir la app.
  ///
  /// Se resuelve con el token, sin red, para abrir al instante aun sin conexión. Si el
  /// backend ya no lo acepta, el 401 de la siguiente petición cierra la sesión.
  Future<void> checkAuthStatus() async {
    String? token;
    try {
      token = await authRepository.getToken();
    } catch (_) {
      // Almacenamiento ilegible (p. ej. tras restaurar un respaldo): se pide login de nuevo
    }

    final datos = token == null ? null : leerPayloadJwt(token);
    final exp = datos?['exp'];
    final vigente = exp is num && DateTime.now().millisecondsSinceEpoch < exp * 1000;
    if (!vigente) {
      await logout();
      return;
    }

    _currentUser = UserEntity(
      id: datos!['sub'].toString(),
      nombre: '',
      email: (datos['email'] ?? '').toString(),
      rol: (datos['role'] ?? 'usuario').toString(),
      token: token,
    );
    _status = AuthStatus.authenticated;
    _errorMessage = null;
    _syncSession(_currentUser!);
    notifyListeners();
  }

  /// Cierra la sesión activa y elimina credenciales seguras.
  Future<void> logout() async {
    if (_currentUser != null && onBeforeLogout != null) {
      try {
        await onBeforeLogout!();
      } catch (_) {
        // Si no hay red o el token expiró, igual se debe cerrar la sesión local.
      }
    }
    await authRepository.logout();
    _currentUser = null;
    _status = AuthStatus.unauthenticated;
    _errorMessage = null;
    sessionProvider?.clearSession();
    notifyListeners();
  }

  /// Maneja la expiración de sesión por error 401.
  void handleUnauthorized() {
    _currentUser = null;
    _errorMessage = 'Sesión expirada. Inicia sesión nuevamente.';
    _status = AuthStatus.error;
    sessionProvider?.clearSession();
    notifyListeners();
  }

  /// Limpia el mensaje de error para reintentos del usuario en pantalla.
  void clearError() {
    _errorMessage = null;
    if (_status == AuthStatus.error) {
      _status = _currentUser != null
          ? AuthStatus.authenticated
          : AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  /// Sincroniza el rol y token con el AuthSessionProvider que escucha GoRouter.
  void _syncSession(UserEntity user) {
    if (sessionProvider != null) {
      final role = UserRole.fromString(user.rol);
      sessionProvider!.setSession(
        token: user.token ?? '',
        role: role,
      );
    }
  }
}
