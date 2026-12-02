import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/errors/failures.dart';
import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/admin/domain/entities/admin_disputa_detalle_entity.dart';
import 'package:tandea/features/admin/domain/entities/admin_disputa_entity.dart';
import 'package:tandea/features/admin/domain/entities/admin_metricas_entity.dart';
import 'package:tandea/features/admin/domain/entities/admin_usuario_entity.dart';
import 'package:tandea/features/admin/domain/repositories/admin_repository.dart';
import 'package:tandea/features/admin/presentation/providers/admin_provider.dart';
import 'package:tandea/features/admin/presentation/screens/admin_administradores_screen.dart';
import 'package:tandea/features/auth/domain/entities/user_role.dart';
import 'package:tandea/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';

String _jwtConSub(int sub) {
  final header = base64Url.encode(utf8.encode(jsonEncode({'alg': 'HS256'})));
  final payload = base64Url.encode(
    utf8.encode(jsonEncode({'sub': sub, 'role': 'admin_global'})),
  );
  return '$header.$payload.firma';
}

class FakeAdminAdministradoresRepository implements AdminRepository {
  List<AdminUsuarioEntity> admins = [
    const AdminUsuarioEntity(
      idUser: 1,
      name: 'Administrador',
      lastName: 'Principal',
      email: 'admin@tandea.com',
      role: 'admin_global',
      active: true,
    ),
    const AdminUsuarioEntity(
      idUser: 2,
      name: 'Sofía',
      lastName: 'Martínez',
      email: 'sofia.admin@tandea.com',
      role: 'admin_global',
      active: true,
    ),
  ];

  String? ultimoCorreoCreado;
  int? ultimoIdEstadoCambiado;
  bool? ultimoActiveEnviado;

  @override
  Future<Result<List<AdminUsuarioEntity>>> listarAdministradores({
    String? q,
    bool? active,
  }) async {
    var filtrados = admins;
    if (q != null && q.trim().isNotEmpty) {
      final t = q.trim().toLowerCase();
      filtrados = filtrados
          .where((a) =>
              a.nombreCompleto.toLowerCase().contains(t) ||
              a.email.toLowerCase().contains(t))
          .toList();
    }
    return Success(filtrados);
  }

  @override
  Future<Result<AdminUsuarioEntity>> crearAdministrador({
    required String name,
    required String lastName,
    required String email,
  }) async {
    ultimoCorreoCreado = email;
    final nuevo = AdminUsuarioEntity(
      idUser: 3,
      name: name,
      lastName: lastName,
      email: email,
      role: 'admin_global',
      active: true,
    );
    admins = [nuevo, ...admins];
    return Success(nuevo);
  }

  @override
  Future<Result<AdminUsuarioEntity>> cambiarEstadoAdministrador(
    int idUser, {
    required bool active,
  }) async {
    ultimoIdEstadoCambiado = idUser;
    ultimoActiveEnviado = active;
    admins = admins.map((a) {
      if (a.idUser == idUser) return a.copyWith(active: active);
      return a;
    }).toList();
    return Success(admins.firstWhere((a) => a.idUser == idUser));
  }

  @override
  Future<Result<AdminMetricasEntity>> obtenerMetricas() async =>
      const Error(ServerFailure('No usado'));

  @override
  Future<Result<List<AdminUsuarioEntity>>> buscarUsuarios({
    String? q,
    bool? active,
  }) async =>
      const Success([]);

  @override
  Future<Result<AdminUsuarioEntity>> suspenderUsuario(
    int idUser, {
    String? motivo,
  }) async =>
      const Error(ServerFailure('No usado'));

  @override
  Future<Result<List<TandaEntity>>> listarTandasAdmin({
    String? search,
    String? status,
  }) async =>
      const Success([]);

  @override
  Future<Result<List<AdminDisputaEntity>>> listarDisputas({
    String? status,
    int? idTanda,
  }) async =>
      const Success([]);

  @override
  Future<Result<AdminDisputaDetalleEntity>> obtenerDetalleDisputa(
    int idDispute,
  ) async =>
      const Error(ServerFailure('No usado'));

  @override
  Future<Result<AdminDisputaEntity>> resolverDisputa({
    required int idDispute,
    required String accion,
    required String notas,
  }) async =>
      const Error(ServerFailure('No usado'));
}

void main() {
  testWidgets('AdminAdministradoresScreen lista admins, crea uno nuevo y cambia estado de otro',
      (WidgetTester tester) async {
    final session = AuthSessionProvider()
      ..setSession(token: _jwtConSub(1), role: UserRole.adminGlobal);
    final fakeRepo = FakeAdminAdministradoresRepository();
    final provider = AdminProvider(adminRepository: fakeRepo);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthSessionProvider>.value(value: session),
          ChangeNotifierProvider<AdminProvider>.value(value: provider),
        ],
        child: const MaterialApp(
          home: AdminAdministradoresScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Muestra ambos admins, marca al actual como "Tú" y oculta botón de estado propio
    expect(find.byKey(const Key('admin_item_1')), findsOneWidget);
    expect(find.byKey(const Key('admin_item_2')), findsOneWidget);
    expect(find.text('Tú'), findsOneWidget);
    expect(find.byKey(const Key('btn_estado_admin_1')), findsNothing);
    expect(find.byKey(const Key('btn_estado_admin_2')), findsOneWidget);

    // Abrir diálogo para agregar un nuevo administrador
    await tester.tap(find.byKey(const Key('fab_agregar_admin')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dialog_agregar_admin')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('input_admin_nombre')), 'Laura');
    await tester.enterText(find.byKey(const Key('input_admin_apellido')), 'Gómez');
    await tester.enterText(
      find.byKey(const Key('input_admin_correo')),
      'laura.admin@tandea.com',
    );
    await tester.tap(find.byKey(const Key('btn_confirmar_crear_admin')));
    await tester.pumpAndSettle();

    expect(fakeRepo.ultimoCorreoCreado, 'laura.admin@tandea.com');
    expect(find.byKey(const Key('admin_item_3')), findsOneWidget);
    expect(
      find.textContaining('Se envió una contraseña aleatoria a laura.admin@tandea.com'),
      findsOneWidget,
    );

    // Desactivar a otro administrador (id 2)
    await tester.tap(find.byKey(const Key('btn_estado_admin_2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dialog_cambiar_estado_admin')), findsOneWidget);

    await tester.tap(find.byKey(const Key('btn_confirmar_cambio_estado_admin')));
    await tester.pumpAndSettle();

    expect(fakeRepo.ultimoIdEstadoCambiado, 2);
    expect(fakeRepo.ultimoActiveEnviado, false);
    expect(find.text('Inactivo'), findsOneWidget);
    expect(find.text('Reactivar'), findsOneWidget);
  });
}
