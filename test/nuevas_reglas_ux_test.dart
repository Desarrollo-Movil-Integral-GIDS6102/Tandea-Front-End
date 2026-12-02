import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/errors/failures.dart';
import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/auth/domain/entities/user_entity.dart';
import 'package:tandea/features/auth/domain/repositories/perfil_repository.dart';
import 'package:tandea/features/auth/presentation/providers/perfil_provider.dart';
import 'package:tandea/features/auth/presentation/screens/perfil_screen.dart';
import 'package:tandea/features/tandas/data/models/tanda_model.dart';
import 'package:tandea/features/tandas/domain/entities/seguimiento_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/domain/entities/unirse_tanda_result.dart';
import 'package:tandea/features/tandas/domain/repositories/tandas_repository.dart';
import 'package:tandea/features/tandas/domain/usecases/unirse_tanda_usecase.dart';
import 'package:tandea/features/tandas/presentation/providers/tanda_detalle_provider.dart';
import 'package:tandea/features/tandas/presentation/screens/tanda_detalle_screen.dart';

class _FakeTandasEditRepo implements TandasRepository {
  TandaEntity tanda;
  String? nombreEditado;
  String? descripcionEditada;

  _FakeTandasEditRepo(this.tanda);

  @override
  Future<Result<TandaEntity>> getTandaById(String id) async => Success(tanda);

  @override
  Future<Result<void>> cerrarNumeroMuerto(String id) async => const Success(null);

  @override
  Future<Result<int>> salirDeTanda(String id) async => const Success(1);

  @override
  Future<Result<int>> liberarNumero(String idTanda, int idNumber) async => const Success(0);

  @override
  Future<Result<TandaEntity>> actualizarTanda(
    String id, {
    required String nombre,
    String? descripcion,
  }) async {
    nombreEditado = nombre;
    descripcionEditada = descripcion;
    tanda = tanda.copyWith(nombre: nombre, descripcion: descripcion);
    return Success(tanda);
  }

  @override
  Future<Result<List<TandaEntity>>> getTandas() async => const Success([]);
  @override
  Future<Result<List<TandaEntity>>> getMisTandas({required String rol}) async => const Success([]);
  @override
  Future<Result<TandaEntity>> createTanda(Map<String, dynamic> data) async => Success(tanda);
  @override
  Future<Result<TandaEntity>> getTandaByInviteCode(String inviteCode) async => Success(tanda);
  @override
  Future<Result<TandaEntity>> iniciarTanda(String id) async => Success(tanda);
  @override
  Future<Result<UnirseTandaResult>> joinTanda(JoinTandaParams params) async =>
      Success(UnirseTandaResult(tanda: tanda, numeroAsignado: 1));
  @override
  Future<Result<SeguimientoTanda>> getSeguimiento(String idTanda) async =>
      const Error(ServerFailure('Sin seguimiento'));
}

class _FakePerfilEliminacionRepo implements PerfilRepository {
  EstadoEliminacionCuenta estadoEliminacion;

  _FakePerfilEliminacionRepo(this.estadoEliminacion);

  @override
  Future<Result<UserEntity>> obtenerPerfil() async => const Success(
        UserEntity(
          id: '10',
          nombre: 'Ana',
          apellido: 'López',
          email: 'ana@tandea.mx',
          rol: 'usuario',
        ),
      );

  @override
  Future<Result<EstadoEliminacionCuenta>> verificarEliminacionCuenta() async =>
      Success(estadoEliminacion);

  @override
  Future<Result<UserEntity>> actualizarPerfil({
    required String nombre,
    required String apellido,
    int? edad,
    String? genero,
  }) =>
      obtenerPerfil();

  @override
  Future<Result<String>> solicitarCodigoPassword() async => const Success('ok');
  @override
  Future<Result<String>> cambiarPassword({required String codigo, required String nuevaPassword}) async =>
      const Success('ok');
  @override
  Future<Result<String>> eliminarCuenta(String password) async => const Success('ok');
  @override
  Future<Result<String>> recuperarPassword(String email) async => const Success('ok');
  @override
  Future<Result<String>> restablecerPassword({
    required String email,
    required String codigo,
    required String nuevaPassword,
  }) async =>
      const Success('ok');
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  testWidgets('exime de pagar todos los números del usuario cuando es su turno de cobrar', (tester) async {
    final tanda = TandaModel.fromJson(const {
      'idTanda': 7,
      'name': 'Tanda 5000',
      'contributionAmount': 1000,
      'numParticipants': 5,
      'status': 'ACTIVA',
      'rolUsuario': 'AMBOS',
      'turnoVigenteNumero': 1,
      'participantes': [
        {'idNumber': 11, 'numberValue': 1, 'roundNumber': 1, 'exentoPorCobro': true, 'userName': 'Ana'},
        {'idNumber': 12, 'numberValue': 2, 'roundNumber': 1, 'exentoPorCobro': true, 'userName': 'Ana'},
      ],
      'misNumeros': [
        {'idNumber': 11, 'numberValue': 1, 'roundNumber': 1, 'exentoPorCobro': true},
        {'idNumber': 12, 'numberValue': 2, 'roundNumber': 1, 'exentoPorCobro': true},
      ],
    });
    final repo = _FakeTandasEditRepo(tanda);
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => TandaDetalleProvider(tandasRepository: repo)..cargar('7'),
        child: const TandaDetalleScreen(idTanda: '7'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('chip_exento_numero_1')), findsOneWidget);
    expect(find.byKey(const Key('chip_exento_numero_2')), findsOneWidget);
    expect(find.byKey(const Key('btn_pagar_numero_1')), findsNothing);
    expect(find.byKey(const Key('btn_pagar_numero_2')), findsNothing);
  });

  testWidgets('permite editar solo nombre y descripción de la tanda protegiendo datos financieros', (tester) async {
    final tanda = TandaModel.fromJson(const {
      'idTanda': 7,
      'name': 'Tanda Inicial',
      'description': 'Regla previa',
      'contributionAmount': 500,
      'numParticipants': 4,
      'status': 'ACTIVA',
      'rolUsuario': 'DUENO',
      'hasDeadNumber': true,
      'participantes': [],
      'misNumeros': [],
    });
    final repo = _FakeTandasEditRepo(tanda);
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => TandaDetalleProvider(tandasRepository: repo)..cargar('7'),
        child: const TandaDetalleScreen(idTanda: '7'),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('btn_editar_tanda')));
    await tester.pumpAndSettle();

    expect(find.text('Datos protegidos (no editables)'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('campo_editar_tanda_nombre')), 'Tanda Renombrada');
    await tester.enterText(find.byKey(const Key('campo_editar_tanda_descripcion')), 'Pagos los viernes');
    await tester.tap(find.byKey(const Key('btn_guardar_edicion_tanda')));
    await tester.pumpAndSettle();

    expect(repo.nombreEditado, 'Tanda Renombrada');
    expect(repo.descripcionEditada, 'Pagos los viernes');
  });

  testWidgets('bloquea eliminación de cuenta si el usuario tiene tandas pendientes o activas', (tester) async {
    final repo = _FakePerfilEliminacionRepo(const EstadoEliminacionCuenta(
      puedeEliminar: false,
      diasRetencion: 30,
      tandasPendientes: [
        TandaPendienteEliminacion(
          idTanda: 9,
          nombre: 'Tanda Oficina',
          status: 'ACTIVA',
          rol: 'organizador',
        ),
      ],
    ));
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => PerfilProvider(perfilRepository: repo)..cargar(),
        child: const PerfilScreen(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.byKey(const Key('btn_eliminar_cuenta')));
    await tester.tap(find.byKey(const Key('btn_eliminar_cuenta')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('dialogo_bloqueo_eliminacion')), findsOneWidget);
    expect(find.text('Tanda Oficina'), findsOneWidget);
  });
}
