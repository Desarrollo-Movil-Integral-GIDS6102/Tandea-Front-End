import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/utils/formato_moneda.dart';
import 'package:tandea/core/widgets/primary_button.dart';
import 'package:tandea/features/entregas/domain/entities/entrega_entity.dart';
import 'package:tandea/features/entregas/presentation/providers/entrega_provider.dart';
import 'package:tandea/features/pagos/presentation/widgets/campos_monto_hibrido.dart';
import 'package:tandea/features/pagos/presentation/widgets/comprobante_selector.dart';

/// Datos del turno vigente que recibe [RegistrarEntregaScreen] por `extra`.
class RegistrarEntregaArgs {
  final int idNumber;
  final int numero;
  final String nombreReceptor;

  /// Lo que se entrega: el total del turno menos números propios, adeudos previos y cuotas no confirmadas.
  final double total;

  /// Total del turno si todos hubieran pagado; si es mayor que [total] se muestra el descuento.
  final double? totalTurno;
  final int cuotasNoConfirmadas;
  final int numerosPropiosReceptor;
  final double descuentoNumerosPropios;
  final int adeudosTurnosAnteriores;
  final double descuentoAdeudosAnteriores;
  final String? motivoRechazoPrevio;

  /// `true` cuando el organizador es el dueño del turno que cobra:
  /// se auto-confirma y cierra el turno en un toque sin exigir comprobante obligatorio.
  final bool esAutoEntregaOrganizador;

  /// Por qué la entrega no se puede registrar todavía; null si sí se puede.
  final String? motivoBloqueo;

  const RegistrarEntregaArgs({
    required this.idNumber,
    required this.numero,
    required this.nombreReceptor,
    required this.total,
    this.totalTurno,
    this.cuotasNoConfirmadas = 0,
    this.numerosPropiosReceptor = 0,
    this.descuentoNumerosPropios = 0,
    this.adeudosTurnosAnteriores = 0,
    this.descuentoAdeudosAnteriores = 0,
    this.motivoRechazoPrevio,
    this.esAutoEntregaOrganizador = false,
    this.motivoBloqueo,
  });

  /// Descuento total aplicado al turno; 0 si no hay.
  double get descuento => (totalTurno ?? total) > total ? (totalTurno ?? total) - total : 0;
}

/// El organizador registra la entrega del dinero del turno con foto de evidencia.
class RegistrarEntregaScreen extends StatefulWidget {
  final RegistrarEntregaArgs args;

  const RegistrarEntregaScreen({super.key, required this.args});

  @override
  State<RegistrarEntregaScreen> createState() => _RegistrarEntregaScreenState();
}

class _RegistrarEntregaScreenState extends State<RegistrarEntregaScreen> {
  late final _transferencia = TextEditingController(text: widget.args.total.toStringAsFixed(2));
  final _efectivo = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<EntregaProvider>().cargarHistorialNumero(widget.args.idNumber);
      }
    });
  }

  @override
  void dispose() {
    _transferencia.dispose();
    _efectivo.dispose();
    super.dispose();
  }

  double get _montoTransferencia => parsearMonto(_transferencia.text) ?? 0;
  double get _montoEfectivo => parsearMonto(_efectivo.text) ?? 0;

  bool get _sumaValida =>
      montoACentavos(_montoTransferencia) + montoACentavos(_montoEfectivo) ==
      montoACentavos(widget.args.total);

  Future<void> _registrar() async {
    final esAuto = widget.args.esAutoEntregaOrganizador;
    final ok = await context.read<EntregaProvider>().registrar(
          idNumber: widget.args.idNumber,
          transferencia: _montoTransferencia,
          efectivo: _montoEfectivo,
          evidenciaOpcional: esAuto,
        );
    if (!ok || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        esAuto
            ? '¡Listo! Tu cobro quedó confirmado y el turno se cerró automáticamente.'
            : 'Entrega registrada. Falta que el participante la confirme.',
      ),
      backgroundColor: AppColors.success,
    ));
    if (context.canPop()) context.pop();
  }

  String _textoDescuento(RegistrarEntregaArgs args) {
    final partes = <String>[];
    if (args.numerosPropiosReceptor > 0) {
      partes.add(
        '${args.numerosPropiosReceptor} ${args.numerosPropiosReceptor == 1 ? 'número propio' : 'números propios'}',
      );
    }
    if (args.adeudosTurnosAnteriores > 0) {
      partes.add(
        '${args.adeudosTurnosAnteriores} ${args.adeudosTurnosAnteriores == 1 ? 'adeudo previo' : 'adeudos previos'}',
      );
    }
    if (args.cuotasNoConfirmadas > 0) {
      partes.add(
        '${args.cuotasNoConfirmadas} ${args.cuotasNoConfirmadas == 1 ? 'cuota no confirmada' : 'cuotas no confirmadas'}',
      );
    }
    final motivo = partes.isEmpty ? 'ajustes del turno' : partes.join(' + ');
    return 'Total del turno ${formatearMonedaMxn(args.totalTurno!)} − $motivo (${formatearMonedaMxn(args.descuento)})';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EntregaProvider>();
    final args = widget.args;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          args.esAutoEntregaOrganizador
              ? 'Cobrar mi turno'
              : (args.motivoRechazoPrevio != null
                  ? 'Nuevo comprobante de entrega'
                  : 'Registrar entrega'),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border),
              ),
              child: args.esAutoEntregaOrganizador
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.verified_rounded, color: AppColors.success, size: 22),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tu turno #${args.numero}',
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Recaudado de otros participantes: ${formatearMonedaMxn(args.total)}',
                          key: const Key('entrega_total'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Tus propios números no se pagan en este turno. Al confirmar, tu cobro se registra automáticamente sin comprobante y la tanda avanza al siguiente turno.',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                        if (args.cuotasNoConfirmadas > 0) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Nota: aún hay ${args.cuotasNoConfirmadas} ${args.cuotasNoConfirmadas == 1 ? 'cuota' : 'cuotas'} de otros participantes sin confirmar.',
                            style: const TextStyle(
                              color: AppColors.warning,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Turno #${args.numero} · ${args.nombreReceptor}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Monto a entregar: ${formatearMonedaMxn(args.total)}',
                          key: const Key('entrega_total'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        if (args.descuento > 0) ...[
                          const SizedBox(height: 8),
                          Text(
                            _textoDescuento(args),
                            key: const Key('entrega_descuento'),
                            style: const TextStyle(color: AppColors.textSecondaryLight, fontSize: 13),
                          ),
                          if (args.numerosPropiosReceptor > 0 || args.adeudosTurnosAnteriores > 0) ...[
                            const Divider(height: 18),
                            if (args.numerosPropiosReceptor > 0)
                              _LineaDescuento(
                                etiqueta:
                                    'Números propios de ${args.nombreReceptor} (${args.numerosPropiosReceptor})',
                                valor: '-${formatearMonedaMxn(args.descuentoNumerosPropios)}',
                              ),
                            if (args.adeudosTurnosAnteriores > 0)
                              _LineaDescuento(
                                etiqueta:
                                    'Cuotas sin pagar de turnos anteriores (${args.adeudosTurnosAnteriores})',
                                valor: '-${formatearMonedaMxn(args.descuentoAdeudosAnteriores)}',
                              ),
                          ],
                        ],
                      ],
                    ),
            ),
            if (args.motivoRechazoPrevio != null && args.motivoRechazoPrevio!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Comprobante anterior rechazado',
                      style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.error),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Motivo: ${args.motivoRechazoPrevio}',
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 3),
                    const Text(
                      'Sube aquí el nuevo comprobante; el anterior queda respaldado en el historial.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ],
            if (args.motivoBloqueo != null) ...[
              const SizedBox(height: 12),
              Text(
                args.motivoBloqueo!,
                key: const Key('entrega_bloqueada'),
                style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
              ),
            ],
            if (!args.esAutoEntregaOrganizador) ...[
              const SizedBox(height: 20),
              CamposMontoHibrido(
                transferenciaController: _transferencia,
                efectivoController: _efectivo,
                habilitado: !provider.enviando,
                onTransferenciaChanged: (_) => setState(() {}),
                onEfectivoChanged: (_) => setState(() {}),
                mensajeSuma: _sumaValida
                    ? null
                    : 'Los dos montos deben sumar ${formatearMonedaMxn(args.total)}',
              ),
              const SizedBox(height: 16),
              ComprobanteSelector(
                requerido: true,
                habilitado: !provider.enviando,
                comprobante: provider.evidencia,
                onComprobanteSeleccionado: provider.seleccionarEvidencia,
              ),
            ],
            if (provider.errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                provider.errorMessage!,
                key: const Key('entrega_error'),
                style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 24),
            PrimaryButton(
              key: const Key('btn_registrar_entrega'),
              text: args.esAutoEntregaOrganizador
                  ? 'Confirmar mi cobro y cerrar turno'
                  : (args.motivoRechazoPrevio != null
                      ? 'Subir nuevo comprobante'
                      : 'Registrar entrega'),
              isLoading: provider.enviando,
              onPressed: _sumaValida &&
                      (args.esAutoEntregaOrganizador || provider.evidencia != null) &&
                      args.motivoBloqueo == null
                  ? _registrar
                  : null,
            ),
            if (provider.historialNumero.isNotEmpty) ...[
              const SizedBox(height: 26),
              _HistorialEntregasPrevias(entregas: provider.historialNumero),
            ],
          ],
        ),
      ),
    );
  }
}

class _LineaDescuento extends StatelessWidget {
  final String etiqueta;
  final String valor;

  const _LineaDescuento({required this.etiqueta, required this.valor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(etiqueta, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          ),
          Text(valor, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.error)),
        ],
      ),
    );
  }
}

class _HistorialEntregasPrevias extends StatelessWidget {
  final List<EntregaEntity> entregas;

  const _HistorialEntregasPrevias({required this.entregas});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Historial de comprobantes de entrega',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        for (final e in entregas)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatearMonedaMxn(e.total),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    Text(
                      e.confirmada
                          ? 'Confirmada'
                          : (e.rechazada ? 'Rechazada' : 'En revisión'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: e.confirmada
                            ? AppColors.success
                            : (e.rechazada ? AppColors.error : AppColors.warning),
                      ),
                    ),
                  ],
                ),
                if (e.motivoRechazo != null && e.motivoRechazo!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Motivo: ${e.motivoRechazo}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
