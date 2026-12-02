import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/routes/route_names.dart';
import 'package:tandea/core/utils/formato_moneda.dart';
import 'package:tandea/features/entregas/presentation/screens/registrar_entrega_screen.dart';
import 'package:tandea/features/pagos/presentation/screens/registrar_pago_screen.dart';
import 'package:tandea/features/tandas/domain/entities/calendario_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/numero_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/seguimiento_tanda.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/presentation/providers/tanda_detalle_provider.dart';

/// Detalle de tanda reorganizado con diseño Hub de 3 pestañas limpias (Propuesta A):
/// Cabecera compacta + `Mis números` | `Turnos` | `Agenda`.
class TandaDetalleScreen extends StatelessWidget {
  final String idTanda;

  const TandaDetalleScreen({super.key, required this.idTanda});

  Future<void> _recargar(BuildContext context) =>
      context.read<TandaDetalleProvider>().cargar(idTanda);

  Future<void> _apartarNumeros(BuildContext context, TandaEntity tanda) async {
    await context.push(RouteNames.seleccionarNumero, extra: tanda);
    if (context.mounted) await _recargar(context);
  }

  Future<void> _pagar(
    BuildContext context,
    TandaEntity tanda,
    NumeroTanda numero, {
    int? idPagoPendienteReemplazo,
  }) async {
    await context.push(
      RouteNames.registrarPago,
      extra: RegistrarPagoArgs(
        nombreTanda: tanda.nombre,
        idNumber: numero.idNumber,
        cuota: tanda.monto,
        numeroTurno: numero.numberValue,
        vuelta: numero.roundNumber,
        idPagoPendienteReemplazo: idPagoPendienteReemplazo,
        motivoRechazoPrevio: numero.pagoRechazado ? numero.motivoRechazoPago : null,
      ),
    );
    if (context.mounted) await _recargar(context);
  }

  Future<void> _confirmarRecepcion(
    BuildContext context,
    NumeroTanda numero, {
    bool vistaOrganizador = false,
  }) async {
    await context.push(
      RouteNames.entregaDetalle(numero.idPayout!),
      extra: vistaOrganizador,
    );
    if (context.mounted) await _recargar(context);
  }

  Future<void> _editarTanda(BuildContext context, TandaEntity tanda) async {
    final resultado = await showModalBottomSheet<({String nombre, String descripcion})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditarTandaSheet(tanda: tanda),
    );
    if (resultado == null || !context.mounted) return;

    final provider = context.read<TandaDetalleProvider>();
    final ok = await provider.editarDetalles(
      nombre: resultado.nombre,
      descripcion: resultado.descripcion,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        ok
            ? 'Cambios guardados y sincronizados'
            : (provider.errorMessage ?? 'No se pudieron guardar los cambios'),
      ),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));
  }

  Future<void> _registrarEntrega(BuildContext context, TandaEntity tanda, NumeroTanda numero) async {
    final totalCompleto = tanda.monto * tanda.totalParticipantes;
    final esAutoEntrega = tanda.esOrganizador &&
        tanda.misNumeros.any((n) => n.idNumber == numero.idNumber);

    final seguimiento =
        await context.read<TandaDetalleProvider>().tandasRepository.getSeguimiento(idTanda);
    final turno = seguimiento.when(
      success: (s) => s.turnoVigente?.idNumber == numero.idNumber ? s.turnoVigente : null,
      failure: (_) => null,
    );
    if (!context.mounted) return;

    await context.push(
      RouteNames.registrarEntrega,
      extra: RegistrarEntregaArgs(
        idNumber: numero.idNumber,
        numero: numero.numberValue,
        nombreReceptor: numero.userName ?? 'Participante',
        total: turno?.montoAEntregar ?? totalCompleto,
        totalTurno: turno?.totalTurno ?? totalCompleto,
        cuotasNoConfirmadas: turno?.cuotasNoConfirmadas ?? 0,
        numerosPropiosReceptor: turno?.numerosPropiosReceptor ?? 0,
        descuentoNumerosPropios: turno?.descuentoNumerosPropios ?? 0,
        adeudosTurnosAnteriores: turno?.adeudosTurnosAnteriores ?? 0,
        descuentoAdeudosAnteriores: turno?.descuentoAdeudosAnteriores ?? 0,
        motivoRechazoPrevio: numero.tieneEntregaRechazada ? numero.motivoRechazoEntrega : null,
        esAutoEntregaOrganizador: esAutoEntrega,
        motivoBloqueo: turno?.motivoBloqueo,
      ),
    );
    if (context.mounted) await _recargar(context);
  }

  Future<void> _iniciar(BuildContext context) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Iniciar la tanda?'),
        content: const Text(
          'Ya no se podrán apartar números y los participantes podrán empezar a pagar.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            key: const Key('btn_confirmar_iniciar_tanda'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Iniciar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;
    await context.read<TandaDetalleProvider>().iniciar();
  }

  Future<void> _cerrarNumeroMuerto(BuildContext context) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cerrar fondo del Número Muerto?'),
        content: const Text(
          'El dinero recaudado en el turno #0 se mantiene dentro de la tanda como fondo de respaldo y avanzaremos al turno #1.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Cerrar fondo e iniciar #1'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;

    final provider = context.read<TandaDetalleProvider>();
    final ok = await provider.cerrarNumeroMuerto();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        ok
            ? 'Fondo del número muerto recaudado. Ahora corre el turno #1.'
            : (provider.errorMessage ?? 'No se pudo cerrar el turno del número muerto'),
      ),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));
  }

  Future<void> _liberarNumeroIndividual(
    BuildContext context,
    TandaEntity tanda,
    NumeroTanda numero,
  ) async {
    final esUltimoDeParticipante = !tanda.esOrganizador && tanda.misNumeros.length <= 1;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        key: const Key('dialog_liberar_numero'),
        title: Text('¿Liberar el número #${numero.numberValue}?'),
        content: Text(
          esUltimoDeParticipante
              ? 'El número #${numero.numberValue} quedará libre para otros participantes y saldrás de "${tanda.nombre}".'
              : 'El número #${numero.numberValue} quedará disponible nuevamente para cualquier participante.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            key: const Key('btn_confirmar_liberar_numero'),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Sí, liberar'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;

    final provider = context.read<TandaDetalleProvider>();
    final restantes = await provider.liberarNumero(numero.idNumber);
    if (!context.mounted) return;

    final ok = restantes != null;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        ok
            ? (restantes == 0 && !tanda.esOrganizador
                ? 'Liberaste tu número #${numero.numberValue} y saliste de la tanda.'
                : 'El número #${numero.numberValue} quedó disponible nuevamente.')
            : (provider.errorMessage ?? 'No se pudo liberar el número'),
      ),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));

    if (ok && restantes == 0 && !tanda.esOrganizador && context.canPop()) {
      context.pop();
    }
  }

  Future<void> _salirDeTanda(BuildContext context, TandaEntity tanda) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          tanda.esOrganizador
              ? '¿Liberar tus números?'
              : '¿Liberar tus números y salir?',
        ),
        content: Text(
          tanda.esOrganizador
              ? 'Tus números apartados quedarán libres para otros participantes (seguirás siendo el organizador).'
              : 'Todos tus números apartados quedarán disponibles nuevamente y saldrás de "${tanda.nombre}".',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(tanda.esOrganizador ? 'Liberar números' : 'Liberar y salir'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;

    final provider = context.read<TandaDetalleProvider>();
    final ok = await provider.salirDeTanda();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        ok
            ? (tanda.esOrganizador
                ? 'Tus números quedaron disponibles nuevamente.'
                : 'Saliste de la tanda y tus números quedaron libres.')
            : (provider.errorMessage ?? 'No se pudo salir de la tanda'),
      ),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));
    if (ok) {
      if (tanda.esOrganizador) {
        await _recargar(context);
      } else if (context.canPop()) {
        context.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<TandaDetalleProvider>();
    final tanda = provider.tanda;
    final calendario = provider.calendario;

    if (tanda == null) {
      return Scaffold(
        backgroundColor: AppColors.backgroundLight,
        appBar: AppBar(title: const Text('Detalle de la tanda')),
        body: Center(
          child: provider.cargando
              ? const CircularProgressIndicator(color: AppColors.primary)
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        provider.errorMessage ?? 'No se pudo cargar la tanda.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton(
                        onPressed: () => _recargar(context),
                        child: const Text('Reintentar'),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F8FA),
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Text(
            tanda.nombre,
            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
          ),
          actions: [
            if (tanda.puedeEditarDatos)
              IconButton(
                key: const Key('btn_editar_tanda'),
                tooltip: 'Editar nombre y descripción',
                icon: const Icon(Icons.edit_outlined),
                onPressed: provider.editando ? null : () => _editarTanda(context, tanda),
              ),
            if (tanda.esOrganizador && (tanda.inviteCode?.isNotEmpty ?? false))
              IconButton(
                key: const Key('btn_detalle_compartir'),
                tooltip: 'Compartir código',
                icon: const Icon(Icons.share_rounded),
                onPressed: () => context.push(RouteNames.compartirCodigo, extra: tanda),
              ),
          ],
        ),
        body: Column(
          children: [
            // Cabecera compacta fija (Propuesta A)
            _HeroCompacto(tanda: tanda, calendario: calendario),

            // Barra de 3 pestañas limpias
            Container(
              color: Colors.white,
              child: TabBar(
                labelColor: AppColors.primaryDark,
                unselectedLabelColor: AppColors.textSecondary,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5),
                indicatorColor: AppColors.primary,
                indicatorWeight: 3,
                dividerColor: AppColors.border,
                tabs: [
                  const Tab(key: Key('tab_detalle_mios'), text: 'Mis números'),
                  Tab(
                    key: const Key('tab_detalle_turnos'),
                    text: 'Turnos (${tanda.totalParticipantes})',
                  ),
                  const Tab(key: Key('tab_detalle_agenda'), text: 'Agenda'),
                ],
              ),
            ),

            // Contenido limpio por pestaña
            Expanded(
              child: TabBarView(
                children: [
                  // Pestaña 1: Mis números + Acción prioritaria + Reglas
                  RefreshIndicator(
                    onRefresh: () => _recargar(context),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        _AvisoEstado(tanda: tanda),
                        if (provider.errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            provider.errorMessage!,
                            key: const Key('detalle_error'),
                            style: const TextStyle(
                              color: AppColors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        _MisNumeros(
                          tanda: tanda,
                          cargandoAccion: provider.iniciando,
                          onPagar: (n) => _pagar(context, tanda, n),
                          onReemplazarComprobante: (n) => _pagar(
                            context,
                            tanda,
                            n,
                            idPagoPendienteReemplazo: n.idPayment,
                          ),
                          onConfirmarRecepcion: (n) => _confirmarRecepcion(context, n),
                          onLiberarNumero: (n) => _liberarNumeroIndividual(context, tanda, n),
                        ),
                        if (tanda.aceptaNumeros) ...[
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            key: const Key('btn_apartar_numeros'),
                            onPressed: () => _apartarNumeros(context, tanda),
                            icon: const Icon(Icons.add_circle_outline_rounded),
                            label: Text(
                              tanda.misNumeros.isEmpty
                                  ? 'Apartar mis números'
                                  : 'Apartar más números',
                            ),
                          ),
                        ],
                        if (tanda.esPendiente && tanda.misNumeros.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            key: const Key('btn_salir_tanda'),
                            onPressed: provider.iniciando
                                ? null
                                : () => _salirDeTanda(context, tanda),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
                            ),
                            icon: const Icon(Icons.exit_to_app_rounded),
                            label: Text(
                              tanda.esOrganizador
                                  ? 'Liberar mis números apartados'
                                  : (tanda.misNumeros.length > 1
                                      ? 'Liberar todos mis números y salir'
                                      : 'Liberar mi número y salir'),
                            ),
                          ),
                        ],
                        if (tanda.esOrganizador && tanda.esPendiente) ...[
                          const SizedBox(height: 12),
                          _BotonIniciar(
                            tanda: tanda,
                            iniciando: provider.iniciando,
                            onIniciar: () => _iniciar(context),
                          ),
                        ],
                        if (tanda.esOrganizador && tanda.esActiva) ...[
                          const SizedBox(height: 12),
                          _TurnoVigente(
                            tanda: tanda,
                            onRegistrar: (n) => _registrarEntrega(context, tanda, n),
                            onVerEntregaEnviada: (n) =>
                                _confirmarRecepcion(context, n, vistaOrganizador: true),
                            onCerrarNumeroMuerto: () => _cerrarNumeroMuerto(context),
                          ),
                        ],
                        const SizedBox(height: 18),
                        _ReglasCompactas(tanda: tanda),
                      ],
                    ),
                  ),

                  // Pestaña 2: Turnos y Control
                  RefreshIndicator(
                    onRefresh: () => _recargar(context),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        if (tanda.esOrganizador && provider.seguimiento?.turnoVigente != null) ...[
                          _TarjetaCobroVigenteResumen(
                            turno: provider.seguimiento!.turnoVigente!,
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (tanda.esOrganizador) ...[
                          OutlinedButton.icon(
                            key: const Key('btn_ver_seguimiento'),
                            onPressed: () async {
                              await context.push(
                                RouteNames.seguimientoTandaDe(tanda.id),
                                extra: tanda,
                              );
                              if (context.mounted) await _recargar(context);
                            },
                            icon: const Icon(Icons.fact_check_outlined),
                            label: const Text('Ver quién ha pagado (panel completo)'),
                          ),
                          const SizedBox(height: 16),
                        ],
                        _TablaNumeros(tanda: tanda),
                      ],
                    ),
                  ),

                  // Pestaña 3: Agenda (Calendario + Historial)
                  RefreshIndicator(
                    onRefresh: () => _recargar(context),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        if (calendario != null && calendario.turnos.isNotEmpty) ...[
                          _CalendarioTurnosCard(
                            tanda: tanda,
                            calendario: calendario,
                          ),
                          const SizedBox(height: 16),
                        ],
                        OutlinedButton.icon(
                          key: const Key('btn_ver_historial'),
                          onPressed: () =>
                              context.push(RouteNames.historialTandaDe(tanda.id), extra: tanda),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: const Text('Ver historial de pagos y cobros'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cabecera compacta con gradiente Teal: bolsa por turno, código, estado y barra de progreso.
class _HeroCompacto extends StatelessWidget {
  final TandaEntity tanda;
  final CalendarioTanda? calendario;

  const _HeroCompacto({required this.tanda, required this.calendario});

  @override
  Widget build(BuildContext context) {
    final numerosUsuario = <int>[
      for (final n in tanda.misNumeros) n.numberValue,
      if (tanda.misNumeros.isEmpty && tanda.numeroTurnoUsuario != null)
        tanda.numeroTurnoUsuario!,
    ];
    final etiquetaNumero = numerosUsuario.isEmpty
        ? 'Sin asignar'
        : numerosUsuario.map((n) => '#$n').join(', ');

    final totalTurnos = tanda.totalParticipantes > 0 ? tanda.totalParticipantes : 1;
    final completados = tanda.numeros
        .where((n) => !n.isDeadNumber && (n.entregado || n.pagoConfirmado))
        .length
        .clamp(0, totalTurnos);
    final progreso = totalTurnos > 0 ? completados / totalTurnos : 0.0;
    final porcentaje = (progreso * 100).round();

    TurnoCalendario? proximoCobroUsuario;
    if (calendario != null && numerosUsuario.isNotEmpty) {
      for (final t in calendario!.turnos) {
        if (numerosUsuario.contains(t.numero)) {
          proximoCobroUsuario = t;
          break;
        }
      }
    }

    return Container(
      key: const Key('tarjeta_progreso_tanda'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bolsa por turno · ${formatearMonedaMxn(tanda.monto * tanda.totalParticipantes)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Cuota ${formatearMonedaMxn(tanda.monto)} · ${tanda.periodo.toUpperCase()}'
                      '${(tanda.inviteCode?.isNotEmpty ?? false) ? ' · ${tanda.inviteCode}' : ''}',
                      style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Container(
                key: const Key('detalle_estado'),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  tanda.estado.toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  'Número asignado: $etiquetaNumero',
                  key: const Key('numero_asignado_usuario'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '$porcentaje%',
                key: const Key('porcentaje_progreso_tanda'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              key: const Key('barra_progreso_tanda'),
              value: progreso,
              minHeight: 6,
              backgroundColor: Colors.white24,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Progreso: $completados de $totalTurnos turnos',
                key: const Key('texto_progreso_tanda'),
                style: const TextStyle(fontSize: 11.5, color: Colors.white70),
              ),
              if (proximoCobroUsuario != null)
                Text(
                  'Cobro: ${proximoCobroUsuario.fechaCobro}',
                  key: const Key('fecha_cobro_usuario'),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReglasCompactas extends StatelessWidget {
  final TandaEntity tanda;

  const _ReglasCompactas({required this.tanda});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Detalles y reglas',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
          ),
          if (tanda.descripcion != null && tanda.descripcion!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              tanda.descripcion!.trim(),
              key: const Key('detalle_descripcion'),
              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ReglaChip('Cuota ${formatearMonedaMxn(tanda.monto)}'),
              _ReglaChip(tanda.periodo.toUpperCase()),
              _ReglaChip('${tanda.totalParticipantes} números'),
              if (tanda.startDate != null) _ReglaChip('Inicio ${tanda.startDate!.split('T').first}'),
              if (tanda.endDate != null) _ReglaChip('Fin ${tanda.endDate!.split('T').first}'),
              if (tanda.hasDeadNumber == true) const _ReglaChip('Con número muerto'),
            ],
          ),
        ],
      ),
    );
  }
}

class _ReglaChip extends StatelessWidget {
  final String texto;

  const _ReglaChip(this.texto);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        texto,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _TarjetaCobroVigenteResumen extends StatelessWidget {
  final TurnoVigenteSeguimiento turno;

  const _TarjetaCobroVigenteResumen({required this.turno});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Cobro del turno #${turno.numeroTurno}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5),
                ),
              ),
              Text(
                formatearMonedaMxn(turno.montoAEntregar),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
          ),
          const Divider(height: 18),
          _FilaResumen('Bolsa completa', formatearMonedaMxn(turno.totalTurno)),
          if (turno.numerosPropiosReceptor > 0)
            _FilaResumen(
              'Números propios de quien cobra (${turno.numerosPropiosReceptor})',
              '-${formatearMonedaMxn(turno.descuentoNumerosPropios)}',
              rojo: true,
            ),
          if (turno.adeudosTurnosAnteriores > 0)
            _FilaResumen(
              'Adeudos de turnos anteriores (${turno.adeudosTurnosAnteriores})',
              '-${formatearMonedaMxn(turno.descuentoAdeudosAnteriores)}',
              rojo: true,
            ),
          if (turno.cuotasNoConfirmadas > 0)
            _FilaResumen(
              'Cuotas pendientes de confirmar (${turno.cuotasNoConfirmadas})',
              '-${formatearMonedaMxn(turno.descuentoCuotasNoConfirmadas > 0 ? turno.descuentoCuotasNoConfirmadas : turno.descuento)}',
              rojo: true,
            ),
        ],
      ),
    );
  }
}

class _FilaResumen extends StatelessWidget {
  final String label;
  final String valor;
  final bool rojo;

  const _FilaResumen(this.label, this.valor, {this.rojo = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          Text(
            valor,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: rojo ? AppColors.error : AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AvisoEstado extends StatelessWidget {
  final TandaEntity tanda;

  const _AvisoEstado({required this.tanda});

  @override
  Widget build(BuildContext context) {
    final bool esTurnoMuerto =
        tanda.esActiva &&
        (tanda.turnoVigenteNumero == 0 ||
            tanda.numeros.any((n) => n.isDeadNumber && !n.entregado));
    final bool esCobroUsuario = tanda.esActiva && !esTurnoMuerto && tanda.esMiTurnoDeCobro;
    final bool tieneRechazo = tanda.esActiva && tanda.misNumeros.any((n) => n.pagoRechazado);
    final bool tieneEntregaPorConfirmar =
        tanda.esActiva && tanda.misNumeros.any((n) => n.entregaPorConfirmar);

    final String titulo;
    final String texto;
    final Color color;
    final IconData icono;

    if (esTurnoMuerto) {
      titulo = 'Turno #0 · Fondo de Número Muerto';
      texto =
          'En este primer turno todos pagan su cuota sin excepción. El dinero se mantiene dentro de la tanda como fondo de respaldo.';
      color = AppColors.warning;
      icono = Icons.shield_outlined;
    } else if (tieneEntregaPorConfirmar) {
      titulo = '¡El organizador ya envió tu dinero!';
      texto =
          'Revisa el comprobante abajo y confirma que lo recibiste (o recházalo si hay algún error).';
      color = AppColors.success;
      icono = Icons.celebration_rounded;
    } else if (esCobroUsuario) {
      titulo = '¡Es tu turno de cobrar!';
      texto = tanda.esOrganizador
          ? 'Los demás participantes te pagan sus cuotas y tus propios números quedan exentos. Cuando juntes los pagos, marca tu turno como cobrado.'
          : 'No tienes que pagar este turno. Solo espera a que el organizador te entregue tu dinero y confirma cuando lo recibas.';
      color = AppColors.success;
      icono = Icons.celebration_rounded;
    } else if (tieneRechazo) {
      titulo = 'Revisa tu comprobante';
      texto =
          'Un comprobante fue rechazado. Puedes subir uno nuevo abajo conservando el historial.';
      color = AppColors.error;
      icono = Icons.error_outline_rounded;
    } else if (tanda.esActiva) {
      titulo = 'Tanda en curso';
      texto = tanda.esOrganizador
          ? 'Tus pagos y cobros propios se confirman automáticamente.'
          : 'Ya puedes registrar los pagos de tus números.';
      color = AppColors.primary;
      icono = Icons.info_outline_rounded;
    } else if (tanda.esPendiente) {
      final libres = tanda.numerosDisponibles?.length ?? 0;
      titulo = libres > 0 ? 'Esperando participantes' : 'Lista para iniciar';
      texto = 'La tanda aún no inicia${libres > 0 ? ' (quedan $libres números libres)' : ''}. '
          'Los pagos se habilitan cuando el organizador la inicie.';
      color = AppColors.warning;
      icono = Icons.schedule_rounded;
    } else {
      titulo = 'Tanda ${tanda.estado.toLowerCase()}';
      texto = 'Esta tanda está ${tanda.estado.toLowerCase()}.';
      color = AppColors.textSecondary;
      icono = Icons.check_circle_outline_rounded;
    }

    return Container(
      key: const Key('detalle_aviso_estado'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(fontWeight: FontWeight.w800, color: color, fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(texto, style: const TextStyle(fontSize: 12.5, height: 1.3)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MisNumeros extends StatelessWidget {
  final TandaEntity tanda;
  final bool cargandoAccion;
  final ValueChanged<NumeroTanda> onPagar;
  final ValueChanged<NumeroTanda> onReemplazarComprobante;
  final ValueChanged<NumeroTanda> onConfirmarRecepcion;
  final ValueChanged<NumeroTanda> onLiberarNumero;

  const _MisNumeros({
    required this.tanda,
    required this.cargandoAccion,
    required this.onPagar,
    required this.onReemplazarComprobante,
    required this.onConfirmarRecepcion,
    required this.onLiberarNumero,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (tanda.misNumeros.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Text(
              'Aún no tienes números en esta tanda.',
              style: TextStyle(color: AppColors.textSecondaryLight),
            ),
          )
        else
          for (final n in tanda.misNumeros)
            Container(
              key: Key('mi_numero_${n.numberValue}'),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: CircleAvatar(
                      backgroundColor: n.exentoPorCobro ? AppColors.success : AppColors.primary,
                      child: Text(
                        '${n.numberValue}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(
                      'Número #${n.numberValue}',
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                    ),
                    subtitle: Text(
                      n.exentoPorCobro
                          ? (tanda.esOrganizador
                              ? 'Hoy es tu turno de cobrar: tus propios números no se pagan.'
                              : 'Hoy te toca cobrar: no pagas este turno, solo espera tu dinero y confirma.')
                          : n.pagoEnRevision
                              ? 'Ya pagaste. Tu pago está siendo analizado por el organizador.'
                              : n.pagoConfirmado
                                  ? (tanda.esOrganizador
                                      ? 'Pago confirmado automáticamente.'
                                      : 'El organizador confirmó tu pago.')
                                  : n.pagoRechazado
                                      ? 'Comprobante rechazado. Sube uno nuevo para regularizar.'
                                      : 'Vuelta ${n.roundNumber}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    trailing: n.exentoPorCobro
                        ? Chip(
                            key: Key('chip_exento_numero_${n.numberValue}'),
                            backgroundColor: const Color(0xFFECFDF5),
                            side: const BorderSide(color: Color(0xFF6EE7B7)),
                            label: const Text(
                              'Exento',
                              style: TextStyle(
                                color: Color(0xFF047857),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            visualDensity: VisualDensity.compact,
                          )
                        : (n.pagoConfirmado || n.pagoEnRevision)
                            ? Chip(
                                key: Key('estado_pago_numero_${n.numberValue}'),
                                label: Text(n.pagoConfirmado ? 'Pagado' : 'En revisión'),
                                visualDensity: VisualDensity.compact,
                              )
                            : ElevatedButton(
                                key: Key('btn_pagar_numero_${n.numberValue}'),
                                onPressed: tanda.esActiva ? () => onPagar(n) : null,
                                child: Text(n.pagoRechazado ? 'Subir nuevo' : 'Pagar'),
                              ),
                  ),
                  if (tanda.esPendiente)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: Key('btn_liberar_numero_${n.numberValue}'),
                          onPressed: cargandoAccion ? null : () => onLiberarNumero(n),
                          icon: const Icon(Icons.remove_circle_outline_rounded, size: 16),
                          label: const Text('Liberar este número'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.error,
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                    ),
                  if (n.pagoRechazado && (n.motivoRechazoPago?.isNotEmpty ?? false))
                    Container(
                      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Motivo del rechazo: ${n.motivoRechazoPago}',
                        style: const TextStyle(fontSize: 12.5, color: AppColors.error),
                      ),
                    ),
                  if (n.pagoEnRevision && n.idPayment != null && tanda.esActiva)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          key: Key('btn_cambiar_comprobante_${n.numberValue}'),
                          onPressed: () => onReemplazarComprobante(n),
                          icon: const Icon(Icons.swap_horiz_rounded, size: 16),
                          label: const Text('Cambiar comprobante (conserva historial)'),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                        ),
                      ),
                    ),
                  if (n.entregaPorConfirmar && n.idPayout != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: ElevatedButton(
                        key: Key('btn_confirmar_recepcion_${n.numberValue}'),
                        onPressed: () => onConfirmarRecepcion(n),
                        child: const Text('El organizador te entregó el dinero: confirmar'),
                      ),
                    ),
                  if (n.entregado)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Text(
                        'Turno cobrado ✓',
                        style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w600),
                      ),
                    ),
                ],
              ),
            ),
      ],
    );
  }
}

class _TurnoVigente extends StatelessWidget {
  final TandaEntity tanda;
  final ValueChanged<NumeroTanda> onRegistrar;
  final ValueChanged<NumeroTanda> onVerEntregaEnviada;
  final VoidCallback? onCerrarNumeroMuerto;

  const _TurnoVigente({
    required this.tanda,
    required this.onRegistrar,
    required this.onVerEntregaEnviada,
    this.onCerrarNumeroMuerto,
  });

  @override
  Widget build(BuildContext context) {
    final muertoAbierto = tanda.numeros.any((n) => n.isDeadNumber && !n.entregado) ||
        tanda.turnoVigenteNumero == 0;
    if (muertoAbierto) {
      return ElevatedButton.icon(
        key: const Key('btn_cerrar_numero_muerto'),
        onPressed: onCerrarNumeroMuerto,
        icon: const Icon(Icons.shield_rounded),
        label: const Text('Cerrar fondo (#0) e iniciar turno #1'),
      );
    }

    final abiertos = tanda.numeros.where((n) => !n.isDeadNumber && !n.entregado).toList()
      ..sort((a, b) => a.numberValue.compareTo(b.numberValue));
    if (abiertos.isEmpty) return const SizedBox.shrink();
    final turno = abiertos.first;
    final esTurnoPropioOrg = tanda.misNumeros.any((n) => n.idNumber == turno.idNumber);

    if (turno.entregaPorConfirmar) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Entrega del número #${turno.numberValue} registrada. Falta que la confirme.',
            key: const Key('turno_esperando_confirmacion'),
            style: const TextStyle(color: AppColors.textSecondaryLight),
          ),
          if (turno.idPayout != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('btn_ver_entrega_enviada'),
              onPressed: () => onVerEntregaEnviada(turno),
              icon: const Icon(Icons.swap_horiz_rounded),
              label: const Text('Ver o reemplazar comprobante de entrega'),
            ),
          ],
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (turno.tieneEntregaRechazada) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.error.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
            ),
            child: Text(
              'La entrega anterior del turno #${turno.numberValue} fue rechazada: ${turno.motivoRechazoEntrega}',
              style: const TextStyle(fontSize: 12.5, color: AppColors.error),
            ),
          ),
        ],
        ElevatedButton.icon(
          key: const Key('btn_registrar_entrega'),
          onPressed: () => onRegistrar(turno),
          icon: Icon(esTurnoPropioOrg ? Icons.verified_rounded : Icons.payments_outlined),
          label: Text(
            esTurnoPropioOrg
                ? 'Marcar mi turno #${turno.numberValue} como cobrado'
                : (turno.tieneEntregaRechazada
                    ? 'Subir nuevo comprobante del turno #${turno.numberValue}'
                    : 'Registrar entrega del turno #${turno.numberValue}'),
          ),
        ),
      ],
    );
  }
}

class _BotonIniciar extends StatelessWidget {
  final TandaEntity tanda;
  final bool iniciando;
  final VoidCallback onIniciar;

  const _BotonIniciar({required this.tanda, required this.iniciando, required this.onIniciar});

  @override
  Widget build(BuildContext context) {
    final faltan = tanda.numerosDisponibles?.length ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ElevatedButton.icon(
          key: const Key('btn_iniciar_tanda'),
          onPressed: faltan == 0 && !iniciando ? onIniciar : null,
          icon: iniciando
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.play_arrow_rounded),
          label: const Text('Iniciar tanda'),
        ),
        if (faltan > 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Faltan $faltan números por apartar para poder iniciar.',
              style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
            ),
          ),
      ],
    );
  }
}

class _TablaNumeros extends StatelessWidget {
  final TandaEntity tanda;

  const _TablaNumeros({required this.tanda});

  @override
  Widget build(BuildContext context) {
    final porNumero = {
      for (final n in tanda.numeros.where((n) => n.roundNumber == 1)) n.numberValue: n,
    };
    final primero = tanda.hasDeadNumber == true ? 0 : 1;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Text(
              'Números de la tanda',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
            ),
          ),
          for (var valor = primero; valor <= tanda.totalParticipantes; valor++) ...[
            if (valor > primero) const Divider(height: 1, indent: 16, endIndent: 16),
            ListTile(
              key: Key('fila_numero_$valor'),
              dense: true,
              leading: CircleAvatar(
                radius: 16,
                backgroundColor: valor == 0
                    ? AppColors.success.withValues(alpha: 0.14)
                    : AppColors.primary.withValues(alpha: 0.12),
                child: Text(
                  '#$valor',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: valor == 0 ? AppColors.success : AppColors.primaryDark,
                  ),
                ),
              ),
              title: Text(
                switch (porNumero[valor]) {
                  _ when valor == 0 => 'Número muerto (caja)',
                  null => 'Disponible',
                  final n => n.userName ?? 'Apartado',
                },
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: switch (porNumero[valor]) {
                final n? when n.exentoPorCobro => const Text(
                    'Exento',
                    style: TextStyle(color: AppColors.success, fontWeight: FontWeight.w700),
                  ),
                final n? when n.pagoConfirmado => const Text(
                    'Pagado',
                    style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w700),
                  ),
                final n? when n.pagoEnRevision => const Text(
                    'En revisión',
                    style: TextStyle(color: AppColors.warning, fontWeight: FontWeight.w600),
                  ),
                _ => null,
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _CalendarioTurnosCard extends StatefulWidget {
  final TandaEntity tanda;
  final CalendarioTanda calendario;

  const _CalendarioTurnosCard({
    required this.tanda,
    required this.calendario,
  });

  @override
  State<_CalendarioTurnosCard> createState() => _CalendarioTurnosCardState();
}

class _CalendarioTurnosCardState extends State<_CalendarioTurnosCard> {
  late DateTime _focusedDay;
  DateTime? _selectedDay;

  @override
  void initState() {
    super.initState();
    final primerFecha = widget.calendario.turnos
        .map((t) => t.fechaDate)
        .whereType<DateTime>()
        .firstOrNull;
    _focusedDay = primerFecha ?? DateTime.utc(2026, 1, 1);
    _selectedDay = _focusedDay;
  }

  @override
  Widget build(BuildContext context) {
    final fechas = widget.calendario.turnos
        .map((t) => t.fechaDate)
        .whereType<DateTime>()
        .toList();

    final firstDay = fechas.isNotEmpty
        ? DateTime.utc(fechas.first.year - 1, 1, 1)
        : DateTime.utc(2024, 1, 1);
    final lastDay = fechas.isNotEmpty
        ? DateTime.utc(fechas.last.year + 1, 12, 31)
        : DateTime.utc(2030, 12, 31);

    final focused = _focusedDay.isBefore(firstDay)
        ? firstDay
        : (_focusedDay.isAfter(lastDay) ? lastDay : _focusedDay);

    final misNumerosSet = <int>{
      for (final n in widget.tanda.misNumeros) n.numberValue,
      if (widget.tanda.numeroTurnoUsuario != null) widget.tanda.numeroTurnoUsuario!,
    };

    final turnosDiaSeleccionado = _selectedDay != null
        ? widget.calendario.turnosEnDia(_selectedDay!)
        : const <TurnoCalendario>[];

    return Container(
      key: const Key('calendario_turnos_tanda'),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Calendario de turnos',
              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            const Wrap(
              spacing: 16,
              runSpacing: 6,
              children: [
                _LeyendaMarcador(
                  key: Key('leyenda_fecha_pago'),
                  color: AppColors.primary,
                  etiqueta: 'Fecha de pago',
                ),
                _LeyendaMarcador(
                  key: Key('leyenda_fecha_cobro'),
                  color: AppColors.secondary,
                  etiqueta: 'Fecha de cobro',
                ),
              ],
            ),
            const SizedBox(height: 8),
            TableCalendar<TurnoCalendario>(
              locale: 'es_MX',
              firstDay: firstDay,
              lastDay: lastDay,
              focusedDay: focused,
              selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
              availableCalendarFormats: const {CalendarFormat.month: 'Mes'},
              headerStyle: const HeaderStyle(formatButtonVisible: false, titleCentered: true),
              eventLoader: (day) => widget.calendario.turnosEnDia(day),
              onDaySelected: (selectedDay, focusedDay) {
                setState(() {
                  _selectedDay = selectedDay;
                  _focusedDay = focusedDay;
                });
              },
              onPageChanged: (focusedDay) {
                _focusedDay = focusedDay;
              },
              calendarBuilders: CalendarBuilders<TurnoCalendario>(
                markerBuilder: (context, day, events) {
                  if (events.isEmpty) return null;
                  final turno = events.first;
                  final esMiCobro = misNumerosSet.contains(turno.numero);
                  return Positioned(
                    bottom: 2,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          key: Key('marcador_pago_${turno.fechaCobro}'),
                          width: 7,
                          height: 7,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        if (!turno.esNumeroMuerto)
                          Container(
                            key: Key('marcador_cobro_${turno.fechaCobro}'),
                            width: esMiCobro ? 9 : 7,
                            height: esMiCobro ? 9 : 7,
                            margin: const EdgeInsets.symmetric(horizontal: 1.5),
                            decoration: BoxDecoration(
                              color: esMiCobro ? AppColors.success : AppColors.secondary,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (turnosDiaSeleccionado.isNotEmpty) ...[
              const Divider(height: 20),
              for (final t in turnosDiaSeleccionado)
                Container(
                  key: Key('detalle_turno_${t.numero}'),
                  padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor:
                            t.esNumeroMuerto ? AppColors.textSecondaryLight : AppColors.primary,
                        child: Text(
                          '#${t.numero}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.esNumeroMuerto
                                  ? 'Turno #${t.turno}: Número muerto (caja)'
                                  : 'Turno #${t.turno} • Cobra #${t.numero}${t.nombreUsuario != null ? ' (${t.nombreUsuario})' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              'Fecha: ${t.fechaCobro} • Monto: ${formatearMonedaMxn(t.montoAEsperar)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LeyendaMarcador extends StatelessWidget {
  final Color color;
  final String etiqueta;

  const _LeyendaMarcador({
    super.key,
    required this.color,
    required this.etiqueta,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          etiqueta,
          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondaryLight),
        ),
      ],
    );
  }
}

/// Hoja modal para editar únicamente Nombre y Descripción de la tanda;
/// los campos financieros y estructurales aparecen protegidos con candado.
class _EditarTandaSheet extends StatefulWidget {
  final TandaEntity tanda;

  const _EditarTandaSheet({required this.tanda});

  @override
  State<_EditarTandaSheet> createState() => _EditarTandaSheetState();
}

class _EditarTandaSheetState extends State<_EditarTandaSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.tanda.nombre);
  late final _descripcion = TextEditingController(text: widget.tanda.descripcion ?? '');

  @override
  void dispose() {
    _nombre.dispose();
    _descripcion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + inset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Editar datos de la tanda',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              const Text(
                'Solo puedes modificar el nombre y la descripción. Las reglas financieras están protegidas.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('campo_editar_tanda_nombre'),
                controller: _nombre,
                maxLength: 100,
                decoration: const InputDecoration(labelText: 'Nombre de la tanda'),
                validator: (v) {
                  final limpio = v?.trim() ?? '';
                  if (limpio.length < 3) return 'Escribe al menos 3 caracteres';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('campo_editar_tanda_descripcion'),
                controller: _descripcion,
                maxLines: 3,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Descripción o notas (opcional)',
                  hintText: 'Ej. Pagos los días 1 y 16 por transferencia',
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 16, color: AppColors.textSecondary),
                        SizedBox(width: 6),
                        Text(
                          'Datos protegidos (no editables)',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Cuota: ${formatearMonedaMxn(widget.tanda.monto)} · '
                      'Números: ${widget.tanda.totalParticipantes} · '
                      'Periodicidad: ${widget.tanda.periodo} · '
                      'Número muerto: ${widget.tanda.hasDeadNumber == true ? 'Sí' : 'No'}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                key: const Key('btn_guardar_edicion_tanda'),
                onPressed: () {
                  if (!(_formKey.currentState?.validate() ?? false)) return;
                  Navigator.pop(
                    context,
                    (nombre: _nombre.text.trim(), descripcion: _descripcion.text.trim()),
                  );
                },
                child: const Text('Guardar cambios'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
