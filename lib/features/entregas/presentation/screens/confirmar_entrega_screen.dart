import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/utils/formato_moneda.dart';
import 'package:tandea/core/widgets/primary_button.dart';
import 'package:tandea/features/entregas/presentation/providers/entrega_provider.dart';

/// Quien cobra (o el propio organizador) ve la evidencia, confirma que recibió el dinero,
/// o rechaza el comprobante para que se suba uno nuevo conservando el historial.
class ConfirmarEntregaScreen extends StatelessWidget {
  final int idPayout;
  final bool vistaOrganizador;

  const ConfirmarEntregaScreen({
    super.key,
    required this.idPayout,
    this.vistaOrganizador = false,
  });

  Future<void> _confirmar(BuildContext context) async {
    final ok = await context.read<EntregaProvider>().confirmar(idPayout);
    if (ok && context.mounted && context.canPop()) context.pop();
  }

  Future<void> _rechazar(BuildContext context) async {
    final motivo = await showDialog<String>(
      context: context,
      builder: (_) => _DialogoRechazarEntrega(vistaOrganizador: vistaOrganizador),
    );
    if (motivo == null || motivo.isEmpty || !context.mounted) return;

    final ok = await context.read<EntregaProvider>().rechazar(idPayout, motivo);
    if (!ok || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
        vistaOrganizador
            ? 'Entrega anulada en historial. Ya puedes subir el nuevo comprobante.'
            : 'Comprobante rechazado. El organizador podrá subir uno nuevo conservando el historial.',
      ),
      backgroundColor: AppColors.warning,
    ));
    if (context.canPop()) context.pop();
  }

  Future<void> _reportar(BuildContext context) async {
    var texto = '';
    final motivo = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reportar problema'),
        content: TextField(
          key: const Key('campo_motivo_problema'),
          onChanged: (valor) => texto = valor,
          maxLength: 500,
          maxLines: 3,
          decoration: const InputDecoration(labelText: '¿Qué ocurrió?'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancelar')),
          ElevatedButton(
            key: const Key('btn_enviar_problema'),
            onPressed: () => Navigator.pop(ctx, texto.trim()),
            child: const Text('Enviar'),
          ),
        ],
      ),
    );
    if (motivo == null || motivo.isEmpty || !context.mounted) return;

    final ok = await context.read<EntregaProvider>().reportarProblema(idPayout, motivo);
    if (ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Reportamos el problema. El turno sigue abierto.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EntregaProvider>();
    final entrega = provider.entrega;

    return Scaffold(
      appBar: AppBar(
        title: Text(vistaOrganizador ? 'Detalle de entrega enviada' : 'Confirmar recepción'),
      ),
      body: SafeArea(
        child: entrega == null
            ? Center(
                child: provider.cargando
                    ? const CircularProgressIndicator(color: AppColors.primary)
                    : Text(provider.errorMessage ?? 'No se pudo cargar la entrega.'),
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${entrega.nombreTanda} · Turno #${entrega.numero}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'Total: ${formatearMonedaMxn(entrega.total)}',
                          key: const Key('entrega_total'),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Transferencia: ${formatearMonedaMxn(entrega.transferencia)}'),
                        Text('Efectivo: ${formatearMonedaMxn(entrega.efectivo)}'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (entrega.evidenciaUrl != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: InteractiveViewer(
                        minScale: 1,
                        maxScale: 4,
                        child: Image.network(
                          entrega.evidenciaUrl!,
                          key: const Key('entrega_evidencia'),
                          errorBuilder: (_, _, _) => const Text('No se pudo mostrar la evidencia.'),
                        ),
                      ),
                    ),
                  if (provider.errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      provider.errorMessage!,
                      style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (entrega.confirmada)
                    const Text(
                      'Ya confirmaste esta entrega.',
                      key: Key('entrega_confirmada'),
                      textAlign: TextAlign.center,
                    )
                  else if (entrega.rechazada)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.error.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        'Esta entrega fue rechazada${entrega.motivoRechazo != null ? ': ${entrega.motivoRechazo}' : '.'}',
                        style: const TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                      ),
                    )
                  else if (vistaOrganizador) ...[
                    const Text(
                      'El receptor aún no confirma esta entrega. Si subiste un comprobante equivocado, puedes reemplazarlo:',
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      key: const Key('btn_rechazar_entrega'),
                      onPressed: provider.enviando ? null : () => _rechazar(context),
                      icon: const Icon(Icons.swap_horiz_rounded),
                      label: const Text('Anular y subir nuevo comprobante'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ] else ...[
                    PrimaryButton(
                      key: const Key('btn_si_la_recibi'),
                      text: 'Sí, la recibí',
                      isLoading: provider.enviando,
                      onPressed: () => _confirmar(context),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      key: const Key('btn_rechazar_entrega'),
                      onPressed: provider.enviando ? null : () => _rechazar(context),
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Rechazar comprobante (pedir nuevo)'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      key: const Key('btn_reportar_problema'),
                      onPressed: provider.enviando ? null : () => _reportar(context),
                      child: const Text('Reportar problema'),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

class _DialogoRechazarEntrega extends StatefulWidget {
  final bool vistaOrganizador;

  const _DialogoRechazarEntrega({required this.vistaOrganizador});

  @override
  State<_DialogoRechazarEntrega> createState() => _DialogoRechazarEntregaState();
}

class _DialogoRechazarEntregaState extends State<_DialogoRechazarEntrega> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final valido = _ctrl.text.trim().length >= 5;
    return AlertDialog(
      title: Text(
        widget.vistaOrganizador ? 'Reemplazar comprobante' : 'Rechazar comprobante de entrega',
      ),
      content: TextField(
        key: const Key('campo_motivo_rechazo_entrega'),
        controller: _ctrl,
        maxLength: 500,
        maxLines: 3,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: 'Motivo (mínimo 5 caracteres)',
          hintText: widget.vistaOrganizador
              ? 'Ej. Subí la captura equivocada'
              : 'Ej. El monto o la cuenta no coinciden',
          helperText: 'El intento quedará guardado en el historial.',
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(
          key: const Key('btn_confirmar_rechazo_entrega'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          onPressed: valido ? () => Navigator.pop(context, _ctrl.text.trim()) : null,
          child: const Text('Confirmar rechazo'),
        ),
      ],
    );
  }
}
