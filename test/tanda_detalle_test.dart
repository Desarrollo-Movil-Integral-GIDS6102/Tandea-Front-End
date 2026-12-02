import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/errors/failures.dart';
import 'package:tandea/core/utils/result.dart';
import 'package:tandea/features/tandas/data/models/calendario_tanda_model.dart';
import 'package:tandea/features/tandas/data/models/tanda_model.dart';
import 'package:tandea/features/tandas/domain/entities/calendario_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/seguimiento_tanda.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/domain/entities/unirse_tanda_result.dart';
import 'package:tandea/features/tandas/domain/repositories/calendario_tanda_repository.dart';
import 'package:tandea/features/tandas/domain/repositories/tandas_repository.dart';
import 'package:tandea/features/tandas/domain/usecases/unirse_tanda_usecase.dart';
import 'package:tandea/features/tandas/presentation/providers/tanda_detalle_provider.dart';
import 'package:tandea/features/tandas/presentation/screens/tanda_detalle_screen.dart';

class _FakeRepo implements TandasRepository {
  TandaEntity tanda;
  bool iniciada = false;

  _FakeRepo(this.tanda);

  @override
  Future<Result<TandaEntity>> getTandaById(String id) async => Success(tanda);

  @override
  Future<Result<TandaEntity>> iniciarTanda(String id) async {
    iniciada = true;
    tanda = tanda.copyWith(estado: 'ACTIVA');
    return Success(tanda);
  }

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
  Future<Result<SeguimientoTanda>> getSeguimiento(String idTanda) async =>
      const Error(ServerFailure('Sin seguimiento en esta prueba'));

  @override
  Future<Result<UnirseTandaResult>> joinTanda(JoinTandaParams params) async =>
      Success(UnirseTandaResult(tanda: tanda, numeroAsignado: 1));
}

class _FakeCalendarioRepo implements CalendarioTandaRepository {
  final CalendarioTanda calendario;

  _FakeCalendarioRepo(this.calendario);

  @override
  Future<Result<CalendarioTanda>> getCalendario(String idTanda) async =>
      Success(calendario);
}

CalendarioTanda _calendario() => CalendarioTandaModel.fromJson(const {
      'fechaInicioPagos': '2026-05-04',
      'turnos': [
        {
          'turno': 1,
          'vuelta': 1,
          'numero': 1,
          'esNumeroMuerto': false,
          'usuario': {'idUser': 5, 'nombre': 'Ana'},
          'fechaCobro': '2026-05-04',
          'montoAEsperar': 1500,
        },
        {
          'turno': 2,
          'vuelta': 1,
          'numero': 2,
          'esNumeroMuerto': false,
          'usuario': {'idUser': 8, 'nombre': 'Luis'},
          'fechaCobro': '2026-05-11',
          'montoAEsperar': 1500,
        },
        {
          'turno': 3,
          'vuelta': 1,
          'numero': 3,
          'esNumeroMuerto': false,
          'usuario': {'idUser': 5, 'nombre': 'Ana'},
          'fechaCobro': '2026-05-18',
          'montoAEsperar': 1500,
        },
      ],
    });

/// Respuesta de `GET /tandas/:id` para un usuario con los números #1 y #3.
TandaEntity _detalle({
  required String status,
  List<int> disponibles = const [],
  bool numeroMuerto = false,
  String? estadoPago,
}) =>
    TandaModel.fromJson({
      'idTanda': 7,
      'name': 'Tanda Oficina',
      'contributionAmount': 500,
      'numParticipants': 3,
      'status': status,
      'inviteCode': 'TND-ABC123',
      'hasDeadNumber': numeroMuerto,
      'rolUsuario': 'AMBOS',
      'numerosDisponibles': disponibles,
      'participantes': const [
        {'idNumber': 11, 'numberValue': 1, 'roundNumber': 1, 'idUser': 5, 'isDeadNumber': false, 'userName': 'Ana'},
        {'idNumber': 13, 'numberValue': 3, 'roundNumber': 1, 'idUser': 5, 'isDeadNumber': false, 'userName': 'Ana'},
      ],
      'misNumeros': [
        const {'idNumber': 11, 'numberValue': 1, 'roundNumber': 1, 'isDeadNumber': false},
        {'idNumber': 13, 'numberValue': 3, 'roundNumber': 1, 'isDeadNumber': false, 'estadoPago': estadoPago},
      ],
    });

Future<_FakeRepo> _pump(
  WidgetTester tester,
  TandaEntity tanda, {
  CalendarioTandaRepository? calendarioRepo,
}) async {
  final repo = _FakeRepo(tanda);
  // Pantalla alta para que la lista construya todas las secciones
  tester.view.physicalSize = const Size(1080, 3000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: ChangeNotifierProvider(
      create: (_) => TandaDetalleProvider(
        tandasRepository: repo,
        calendarioRepository: calendarioRepo,
      )..cargar('7'),
      child: const TandaDetalleScreen(idTanda: '7'),
    ),
  ));
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  setUpAll(() => initializeDateFormatting('es_MX'));

  testWidgets('muestra el detalle y mis números aunque la tanda no haya iniciado', (tester) async {
    await _pump(tester, _detalle(status: 'PENDIENTE', disponibles: [2]));

    expect(find.byKey(const Key('mi_numero_1')), findsOneWidget);
    expect(find.byKey(const Key('mi_numero_3')), findsOneWidget);

    final pagar = tester.widget<ElevatedButton>(find.byKey(const Key('btn_pagar_numero_1')));
    expect(pagar.onPressed, isNull, reason: 'el pago se habilita hasta que el organizador inicia');
    expect(find.byKey(const Key('btn_apartar_numeros')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab_detalle_turnos')));
    await tester.pumpAndSettle();
    expect(find.text('Disponible'), findsOneWidget); // el #2
  });

  testWidgets('el organizador no puede iniciar mientras falten números', (tester) async {
    await _pump(tester, _detalle(status: 'PENDIENTE', disponibles: [2]));

    final iniciar = tester.widget<ElevatedButton>(find.byKey(const Key('btn_iniciar_tanda')));
    expect(iniciar.onPressed, isNull);
    expect(find.textContaining('Faltan 1 números'), findsOneWidget);
  });

  testWidgets('al iniciar la tanda se habilita el pago de cada número', (tester) async {
    final repo = await _pump(tester, _detalle(status: 'PENDIENTE'));

    await tester.ensureVisible(find.byKey(const Key('btn_iniciar_tanda')));
    await tester.tap(find.byKey(const Key('btn_iniciar_tanda')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('btn_confirmar_iniciar_tanda')));
    await tester.pumpAndSettle();

    expect(repo.iniciada, isTrue);
    final pagar = tester.widget<ElevatedButton>(find.byKey(const Key('btn_pagar_numero_3')));
    expect(pagar.onPressed, isNotNull);
    expect(find.byKey(const Key('btn_iniciar_tanda')), findsNothing);
    expect(find.byKey(const Key('btn_apartar_numeros')), findsNothing);
  });

  testWidgets('BUG-P4: con número muerto la lista es #0 (caja), #1..#N', (tester) async {
    await _pump(tester, _detalle(status: 'PENDIENTE', disponibles: [2], numeroMuerto: true));
    await tester.tap(find.byKey(const Key('tab_detalle_turnos')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fila_numero_0')), findsOneWidget);
    expect(find.text('Número muerto (caja)'), findsOneWidget);
    expect(find.byKey(const Key('fila_numero_3')), findsOneWidget);
    expect(find.byKey(const Key('fila_numero_4')), findsNothing);
  });

  testWidgets('BUG-P4: sin número muerto no existe el #0', (tester) async {
    await _pump(tester, _detalle(status: 'PENDIENTE', disponibles: [2]));
    await tester.tap(find.byKey(const Key('tab_detalle_turnos')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('fila_numero_0')), findsNothing);
    expect(find.byKey(const Key('fila_numero_1')), findsOneWidget);
    expect(find.byKey(const Key('fila_numero_3')), findsOneWidget);
    expect(find.byKey(const Key('fila_numero_4')), findsNothing);
  });

  testWidgets('quien ya pagó ve que su pago está en revisión y no el botón Pagar', (tester) async {
    await _pump(tester, _detalle(status: 'ACTIVA', estadoPago: 'PENDIENTE'));

    expect(find.byKey(const Key('btn_pagar_numero_3')), findsNothing);
    expect(find.text('En revisión'), findsOneWidget);
    expect(
      find.text('Ya pagaste. Tu pago está siendo analizado por el organizador.'),
      findsOneWidget,
    );
    expect(find.byKey(const Key('btn_pagar_numero_1')), findsOneWidget);
  });

  testWidgets('un pago confirmado se muestra como Pagado', (tester) async {
    await _pump(tester, _detalle(status: 'ACTIVA', estadoPago: 'CONFIRMADO'));

    expect(find.byKey(const Key('btn_pagar_numero_3')), findsNothing);
    expect(find.byKey(const Key('estado_pago_numero_3')), findsOneWidget);
    expect(find.text('Pagado'), findsOneWidget);
  });

  testWidgets('el organizador tiene acceso a ver quién ha pagado', (tester) async {
    await _pump(tester, _detalle(status: 'ACTIVA'));
    await tester.tap(find.byKey(const Key('tab_detalle_turnos')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('btn_ver_seguimiento')), findsOneWidget);
  });

  testWidgets('AP-06: muestra la tarjeta de progreso y el número asignado al usuario', (tester) async {
    await _pump(
      tester,
      _detalle(status: 'ACTIVA', estadoPago: 'CONFIRMADO'),
      calendarioRepo: _FakeCalendarioRepo(_calendario()),
    );

    expect(find.byKey(const Key('tarjeta_progreso_tanda')), findsOneWidget);
    expect(find.byKey(const Key('numero_asignado_usuario')), findsOneWidget);
    expect(find.text('Número asignado: #1, #3'), findsOneWidget);
    expect(find.byKey(const Key('barra_progreso_tanda')), findsOneWidget);
    expect(find.byKey(const Key('texto_progreso_tanda')), findsOneWidget);
  });

  testWidgets('AP-06: el calendario marca las fechas de pago y de cobro de la tanda', (tester) async {
    await _pump(
      tester,
      _detalle(status: 'ACTIVA'),
      calendarioRepo: _FakeCalendarioRepo(_calendario()),
    );
    await tester.tap(find.byKey(const Key('tab_detalle_agenda')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('calendario_turnos_tanda')), findsOneWidget);
    expect(find.byKey(const Key('leyenda_fecha_pago')), findsOneWidget);
    expect(find.byKey(const Key('leyenda_fecha_cobro')), findsOneWidget);

    // Marcadores de pago y de cobro de la tanda para los 3 turnos del mes de mayo 2026
    expect(find.byKey(const Key('marcador_pago_2026-05-04')), findsOneWidget);
    expect(find.byKey(const Key('marcador_pago_2026-05-11')), findsOneWidget);
    expect(find.byKey(const Key('marcador_pago_2026-05-18')), findsOneWidget);

    expect(find.byKey(const Key('marcador_cobro_2026-05-04')), findsOneWidget);
    expect(find.byKey(const Key('marcador_cobro_2026-05-11')), findsOneWidget);
    expect(find.byKey(const Key('marcador_cobro_2026-05-18')), findsOneWidget);
  });
}
