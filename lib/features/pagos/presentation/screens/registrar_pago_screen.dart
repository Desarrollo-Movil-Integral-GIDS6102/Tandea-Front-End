import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/utils/formato_moneda.dart';
import 'package:tandea/core/widgets/primary_button.dart';
import 'package:tandea/features/pagos/domain/entities/metodo_pago.dart';
import 'package:tandea/features/pagos/domain/entities/pago_entity.dart';
import 'package:tandea/features/pagos/presentation/providers/pago_provider.dart';
import 'package:tandea/features/pagos/presentation/widgets/campos_monto_hibrido.dart';
import 'package:tandea/features/pagos/presentation/widgets/comprobante_selector.dart';
import 'package:tandea/features/pagos/presentation/widgets/resumen_monto_card.dart';
import 'package:tandea/features/pagos/presentation/widgets/selector_metodo_pago.dart';

/// Datos que recibe la pantalla al navegar a [RouteNames.registrarPago] por `extra`.
class RegistrarPagoArgs {
  final String nombreTanda;

  /// `id_number` del turno del usuario (lo que espera el backend).
  final int idNumber;

  /// Número visible del turno (`number_value`).
  final int? numeroTurno;
  final int? vuelta;

  /// Cuota de la tanda (monto esperado).
  final double cuota;

  /// Si el participante tenía un pago PENDIENTE y eligió "Cambiar comprobante", se anula antes de subir el nuevo.
  final int? idPagoPendienteReemplazo;

  /// Motivo del último rechazo para mostrárselo claro al usuario.
  final String? motivoRechazoPrevio;

  const RegistrarPagoArgs({
    required this.nombreTanda,
    required this.idNumber,
    required this.cuota,
    this.numeroTurno,
    this.vuelta,
    this.idPagoPendienteReemplazo,
    this.motivoRechazoPrevio,
  });
}

/// Pantalla para que el participante registre su pago o suba un nuevo comprobante (AP-03).
class RegistrarPagoScreen extends StatefulWidget {
  final RegistrarPagoArgs args;

  const RegistrarPagoScreen({super.key, required this.args});

  @override
  State<RegistrarPagoScreen> createState() => _RegistrarPagoScreenState();
}

class _RegistrarPagoScreenState extends State<RegistrarPagoScreen> {
  final _transferenciaController = TextEditingController();
  final _efectivoController = TextEditingController();
  late final _montoController =
      TextEditingController(text: widget.args.cuota.toStringAsFixed(2));
  int? _pagoPendienteReemplazo;

  @override
  void initState() {
    super.initState();
    _pagoPendienteReemplazo = widget.args.idPagoPendienteReemplazo;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PagoProvider>().cargarHistorialNumero(widget.args.idNumber);
      }
    });
  }

  @override
  void dispose() {
    _transferenciaController.dispose();
    _efectivoController.dispose();
    _montoController.dispose();
    super.dispose();
  }

  Future<void> _registrarPago() async {
    final provider = context.read<PagoProvider>();

    if (_pagoPendienteReemplazo != null) {
      final cancelado = await provider.cancelarPagoParaReemplazar(
        _pagoPendienteReemplazo!,
        'Comprobante reemplazado por el participante',
      );
      if (!mounted || !cancelado) return;
      _pagoPendienteReemplazo = null;
    }

    final registrado = await provider.registrarPago(
      idNumber: widget.args.idNumber,
      cuota: widget.args.cuota,
    );

    if (!mounted || !registrado) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        key: const Key('dialogo_pago_enviado'),
        icon: const Icon(Icons.hourglass_top_rounded, color: AppColors.success, size: 40),
        title: const Text('Pago enviado'),
        content: const Text(
          'Tu pago quedó registrado y está esperando la confirmación del organizador.',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );

    if (mounted && context.canPop()) {
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PagoProvider>();
    final args = widget.args;
    final metodo = provider.metodoPago;
    final enviando = provider.enviando;
    final esReemplazo = args.idPagoPendienteReemplazo != null ||
        (args.motivoRechazoPrevio?.isNotEmpty ?? false);

    return Scaffold(
      appBar: AppBar(
        title: Text(esReemplazo ? 'Nuevo comprobante' : 'Registrar pago'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResumenMontoCard(
                nombreTanda: args.nombreTanda,
                numeroTurno: args.numeroTurno,
                vuelta: args.vuelta,
                cuota: args.cuota,
              ),
              if (args.motivoRechazoPrevio != null && args.motivoRechazoPrevio!.isNotEmpty) ...[
                const SizedBox(height: 16),
                Container(
                  key: const Key('aviso_motivo_rechazo_previo'),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.info_outline_rounded, color: AppColors.error, size: 18),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Comprobante anterior rechazado',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Motivo: ${args.motivoRechazoPrevio}',
                        style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Adjunta un nuevo comprobante abajo. El anterior se conserva en el historial.',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ] else if (args.idPagoPendienteReemplazo != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.swap_horiz_rounded, color: AppColors.primary),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Al enviar este nuevo comprobante, el anterior quedará registrado como reemplazado en el historial.',
                          style: TextStyle(fontSize: 12.5, color: AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              const Text(
                '¿Cómo pagaste?',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              SelectorMetodoPago(
                seleccionado: metodo,
                habilitado: !enviando,
                onChanged: provider.seleccionarMetodo,
              ),
              const SizedBox(height: 20),
              if (metodo.esHibrido)
                CamposMontoHibrido(
                  transferenciaController: _transferenciaController,
                  efectivoController: _efectivoController,
                  habilitado: !enviando,
                  onTransferenciaChanged: provider.actualizarMontoTransferencia,
                  onEfectivoChanged: provider.actualizarMontoEfectivo,
                  mensajeSuma: provider.sumaValida(args.cuota) ||
                          (provider.montoTransferencia == null && provider.montoEfectivo == null)
                      ? null
                      : 'Los dos montos deben sumar ${formatearMonedaMxn(args.cuota)}',
                )
              else
                _MontoUnico(
                  metodo: metodo,
                  controller: _montoController,
                  habilitado: !enviando,
                  onChanged: provider.actualizarMontoUnico,
                ),
              const SizedBox(height: 16),
              ComprobanteSelector(
                requerido: metodo.requiereComprobante,
                habilitado: !enviando,
                comprobante: provider.comprobante,
                onComprobanteSeleccionado: provider.seleccionarComprobante,
              ),
              if (provider.errorMessage != null) ...[
                const SizedBox(height: 16),
                _BannerError(
                  mensaje: provider.errorMessage!,
                  onCerrar: provider.clearError,
                ),
              ],
              const SizedBox(height: 24),
              PrimaryButton(
                key: const Key('boton_ya_pague'),
                text: esReemplazo ? 'Enviar nuevo comprobante' : 'Ya pagué',
                isLoading: enviando,
                onPressed: provider.puedeEnviar(args.cuota) ? _registrarPago : null,
              ),
              if (provider.historialNumero.isNotEmpty) ...[
                const SizedBox(height: 28),
                _SeccionHistorialPagos(pagos: provider.historialNumero),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SeccionHistorialPagos extends StatelessWidget {
  final List<PagoEntity> pagos;

  const _SeccionHistorialPagos({required this.pagos});

  void _verImagen(BuildContext context, String url) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: const Text('Comprobante anterior'),
          ),
          body: Center(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Image.network(url, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Historial de comprobantes de este número',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        const Text(
          'Cada comprobante enviado se conserva para transparencia de ambos lados.',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 10),
        for (final p in pagos)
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
                  children: [
                    Icon(
                      p.estaConfirmado
                          ? Icons.check_circle_rounded
                          : (p.estaRechazado ? Icons.cancel_rounded : Icons.schedule_rounded),
                      size: 18,
                      color: p.estaConfirmado
                          ? AppColors.success
                          : (p.estaRechazado ? AppColors.error : AppColors.warning),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${formatearMonedaMxn(p.totalAmount)} · ${p.metodoPago.etiqueta}',
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                      ),
                    ),
                    Text(
                      p.estaConfirmado
                          ? 'Confirmado'
                          : (p.estaRechazado ? 'Rechazado' : 'En revisión'),
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.estaConfirmado
                            ? AppColors.success
                            : (p.estaRechazado ? AppColors.error : AppColors.warning),
                      ),
                    ),
                  ],
                ),
                if (p.rejectionReason != null && p.rejectionReason!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Motivo: ${p.rejectionReason}',
                    style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                  ),
                ],
                if (p.evidenceUrl != null && p.evidenceUrl!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _verImagen(context, p.evidenceUrl!),
                      icon: const Icon(Icons.receipt_outlined, size: 16),
                      label: const Text('Ver comprobante', style: TextStyle(fontSize: 12.5)),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _MontoUnico extends StatelessWidget {
  final MetodoPago metodo;
  final TextEditingController controller;
  final bool habilitado;
  final ValueChanged<String> onChanged;

  const _MontoUnico({
    required this.metodo,
    required this.controller,
    required this.habilitado,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: const Key('campo_monto_unico'),
      controller: controller,
      enabled: habilitado,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
      decoration: InputDecoration(
        labelText:
            metodo == MetodoPago.efectivo ? 'Monto en efectivo' : 'Monto por transferencia',
        prefixText: r'$ ',
      ),
      onChanged: onChanged,
    );
  }
}

class _BannerError extends StatelessWidget {
  final String mensaje;
  final VoidCallback onCerrar;

  const _BannerError({required this.mensaje, required this.onCerrar});

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('banner_error_pago'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              mensaje,
              style: const TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 18, color: AppColors.error),
            onPressed: onCerrar,
          ),
        ],
      ),
    );
  }
}
