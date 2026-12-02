import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tandea/core/routes/app_router.dart';
import 'package:tandea/core/routes/route_names.dart';
import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/auth/domain/entities/user_entity.dart';
import 'package:tandea/features/auth/domain/entities/user_role.dart';
import 'package:tandea/features/auth/domain/repositories/perfil_repository.dart';
import 'package:tandea/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:tandea/features/auth/presentation/providers/perfil_provider.dart';
import 'package:provider/provider.dart';
import 'package:tandea/features/notificaciones/presentation/providers/notificacion_provider.dart';
import 'package:tandea/features/tandas/presentation/providers/tandas_provider.dart';
import 'package:tandea/injection/injection.dart';

import 'notificacion_repository_fake.dart';
import 'tandas_repository_fake.dart';

class _FakePerfilAdminRepo implements PerfilRepository {
  @override
  Future<Result<UserEntity>> obtenerPerfil() async => const Success(
        UserEntity(
          id: '1',
          email: 'admin@tandea.com',
          nombre: 'Administrador',
          apellido: 'Global',
          rol: 'admin_global',
        ),
      );

  @override
  Future<Result<UserEntity>> actualizarPerfil({
    required String nombre,
    required String apellido,
    int? edad,
    String? genero,
  }) =>
      obtenerPerfil();

  @override
  Future<Result<String>> solicitarCodigoPassword() async => const Success('OK');

  @override
  Future<Result<String>> cambiarPassword({
    required String codigo,
    required String nuevaPassword,
  }) async =>
      const Success('OK');

  @override
  Future<Result<String>> recuperarPassword(String email) async => const Success('OK');

  @override
  Future<Result<String>> restablecerPassword({
    required String email,
    required String codigo,
    required String nuevaPassword,
  }) async =>
      const Success('OK');

  @override
  Future<Result<EstadoEliminacionCuenta>> verificarEliminacionCuenta() async =>
      const Success(EstadoEliminacionCuenta(puedeEliminar: false));

  @override
  Future<Result<String>> eliminarCuenta(String password) async => const Success('OK');
}

void main() {
  setUp(() async {
    if (sl.isRegistered<AuthSessionProvider>()) {
      sl.unregister<AuthSessionProvider>();
    }
    sl.registerLazySingleton<AuthSessionProvider>(() => AuthSessionProvider());
    // Cada pestaña de Mis tandas crea su propio TandasProvider desde sl
    if (!sl.isRegistered<TandasProvider>()) {
      sl.registerFactory<TandasProvider>(
        () => TandasProvider(tandasRepository: TandasRepositoryFake()),
      );
    }
    if (!sl.isRegistered<PerfilProvider>()) {
      sl.registerFactory<PerfilProvider>(
        () => PerfilProvider(perfilRepository: _FakePerfilAdminRepo()),
      );
    }
  });

  tearDown(() {
    if (sl.isRegistered<AuthSessionProvider>()) {
      sl.unregister<AuthSessionProvider>();
    }
  });

  testWidgets(
      'Navegación usuario: muestra BottomNavigationBar con Participante y Organizador',
      (WidgetTester tester) async {
    final session = sl<AuthSessionProvider>();
    session.setSession(token: 'token', role: UserRole.usuario);

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => NotificacionProvider(notificacionRepository: NotificacionRepositoryFake()),
        child: MaterialApp.router(
          routerConfig: AppRouter.router,
        ),
      ),
    );
    AppRouter.router.go(RouteNames.tandasParticipante);
    await tester.pumpAndSettle();

    // Debe mostrar la pestaña por defecto: Participante
    expect(find.text('Mis tandas (participante)'), findsAtLeastNWidgets(1));
    expect(find.byType(BottomNavigationBar), findsOneWidget);
    expect(find.text('Participante'), findsOneWidget);
    expect(find.text('Organizador'), findsOneWidget);

    // Tocar la pestaña Organizador
    await tester.tap(find.text('Organizador'));
    await tester.pumpAndSettle();

    // Debe mostrar la pantalla de Organizador
    expect(find.text('Mis tandas (organizador)'), findsAtLeastNWidgets(1));

    // Regresar a la pestaña Participante
    await tester.tap(find.text('Participante'));
    await tester.pumpAndSettle();

    expect(find.text('Mis tandas (participante)'), findsAtLeastNWidgets(1));
  });

  testWidgets('Sin sesión, una pantalla privada redirige a la bienvenida', (tester) async {
    await tester.pumpWidget(MaterialApp.router(routerConfig: AppRouter.router));
    AppRouter.router.go(RouteNames.tandasParticipante);
    await tester.pumpAndSettle();

    expect(
      AppRouter.router.routerDelegate.currentConfiguration.last.matchedLocation,
      RouteNames.welcome,
    );
  });

  testWidgets(
      'Navegación Admin Global: usa sus propios tabs (Panel, Admins, Perfil) y nunca muestra tabs de usuario',
      (WidgetTester tester) async {
    final session = sl<AuthSessionProvider>();
    session.setSession(token: 'token', role: UserRole.adminGlobal);

    await tester.pumpWidget(
      MaterialApp.router(
        routerConfig: AppRouter.router,
      ),
    );
    AppRouter.router.go(RouteNames.admin);
    await tester.pumpAndSettle();

    // Debe mostrar el panel de admin con su propio BottomNavigationBar exclusivo
    expect(find.text('Panel Administrador Global'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('admin_bottom_nav_bar')), findsOneWidget);
    expect(find.text('Panel'), findsOneWidget);
    expect(find.text('Admins'), findsOneWidget);
    expect(find.text('Perfil'), findsOneWidget);
    expect(find.text('Participante'), findsNothing);
    expect(find.text('Organizador'), findsNothing);

    // Cambiar a la pestaña de Admins
    await tester.tap(find.text('Admins'));
    await tester.pumpAndSettle();
    expect(find.text('Administradores'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('admin_bottom_nav_bar')), findsOneWidget);
    expect(find.text('Participante'), findsNothing);

    // Entrar a Perfil (incluso navegando a /perfil) mantiene los tabs de administrador
    AppRouter.router.go(RouteNames.perfil);
    await tester.pumpAndSettle();
    expect(find.text('Mi perfil'), findsOneWidget);
    expect(find.byKey(const Key('perfil_badge_admin')), findsOneWidget);
    expect(find.byKey(const Key('admin_bottom_nav_bar')), findsOneWidget);
    expect(find.text('Participante'), findsNothing);
    expect(find.text('Organizador'), findsNothing);
  });
}
