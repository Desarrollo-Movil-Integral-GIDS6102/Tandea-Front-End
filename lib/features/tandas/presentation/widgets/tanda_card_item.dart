import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/routes/route_names.dart';
import 'package:tandea/features/pagos/presentation/screens/registrar_pago_screen.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';

/// Tarjeta optimizada de tanda para `ListView.builder`.
///
/// Presenta chips de estado de la tanda, métricas financieras, exención de pago
/// cuando es turno de cobro y acciones directas sin fricción.
class TandaCardItem extends StatelessWidget {
  final TandaEntity tanda;
  final String rol;
  final VoidCallback? onTap;

  const TandaCardItem({
    super.key,
    required this.tanda,
    this.rol = 'participante',
    this.onTap,
  });

  bool get isOrganizador => rol == 'organizador' || rol == 'dueno';

  void _navegarAccion(BuildContext context) {
    if (onTap != null) {
      onTap!();
      return;
    }
    context.push(RouteNames.tandaDetalle(tanda.id));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isAlDia = tanda.indicadorPago.esAlDia;
    final esCobroHoy = tanda.esMiTurnoDeCobro;

    return Card(
      key: Key('tanda_card_${tanda.id}'),
      margin: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 7.0),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: esCobroHoy
              ? AppColors.success.withValues(alpha: 0.5)
              : (isAlDia ? AppColors.border : Colors.orange.shade300),
          width: (esCobroHoy || !isAlDia) ? 1.5 : 1.0,
        ),
      ),
      color: AppColors.surfaceLight,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _navegarAccion(context),
        child: Padding(
          padding: const EdgeInsets.all(18.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Encabezado: Icono, Nombre y Chip de Estado de la Tanda
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isOrganizador
                            ? [AppColors.primaryDark, AppColors.primary]
                            : (esCobroHoy
                                ? [AppColors.success, AppColors.primary]
                                : [AppColors.primary, const Color(0xFF14B8A6)]),
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.18),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      isOrganizador
                          ? Icons.workspace_premium_rounded
                          : (esCobroHoy
                              ? Icons.celebration_rounded
                              : Icons.savings_rounded),
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tanda.nombre,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimaryLight,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (tanda.inviteCode != null && tanda.inviteCode!.isNotEmpty) ...[
                              Text(
                                tanda.inviteCode!,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                  color: AppColors.primary,
                                ),
                              ),
                              const Text(' • ', style: TextStyle(color: Colors.grey)),
                            ],
                            Flexible(
                              child: Text(
                                tanda.periodo.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textSecondaryLight,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (tanda.descripcion != null && tanda.descripcion!.trim().isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            tanda.descripcion!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondaryLight,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _buildEstadoTandaChip(tanda.estado),
                ],
              ),
              const SizedBox(height: 15),

              // Contenedor de Métricas Financieras
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12.0),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _buildMetricaItem(
                      'Cuota',
                      '\$${tanda.monto.toStringAsFixed(2)}',
                      isHighlight: true,
                    ),
                    _buildMetricaItem(
                      'Participantes',
                      '${tanda.totalParticipantes}',
                    ),
                    _buildMetricaItem(
                      'Total Tanda',
                      '\$${(tanda.monto * tanda.totalParticipantes).toStringAsFixed(2)}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Pie de la Tarjeta: Indicador de Pago y Acción Inteligente
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (esCobroHoy && !isOrganizador)
                    _buildExentoCobroChip(tanda.id)
                  else
                    _buildIndicadorPagoChip(tanda.indicadorPago, tanda.id),

                  if (isOrganizador)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('btn_seguimiento_${tanda.id}'),
                          tooltip: 'Seguimiento de pagos',
                          onPressed: () {
                            context.push(RouteNames.seguimientoTandaDe(tanda.id), extra: tanda);
                          },
                          icon: const Icon(Icons.fact_check_outlined, size: 20),
                          color: AppColors.primary,
                          visualDensity: VisualDensity.compact,
                        ),
                        OutlinedButton.icon(
                          key: Key('btn_compartir_${tanda.id}'),
                          onPressed: () {
                            context.push(RouteNames.compartirCodigo, extra: tanda);
                          },
                          icon: const Icon(Icons.share_rounded, size: 16),
                          label: const Text('Compartir', style: TextStyle(fontSize: 12.5)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            side: const BorderSide(color: AppColors.primary),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ],
                    )
                  // Si es su turno de cobrar, NUNCA se muestra el botón de pagar
                  else if (tanda.idNumberUsuario != null && tanda.esActiva && !esCobroHoy)
                    FilledButton.icon(
                      key: Key('btn_pagar_${tanda.id}'),
                      onPressed: () {
                        context.push(
                          RouteNames.registrarPago,
                          extra: RegistrarPagoArgs(
                            nombreTanda: tanda.nombre,
                            idNumber: tanda.idNumberUsuario!,
                            numeroTurno: tanda.numeroTurnoUsuario,
                            vuelta: 1,
                            cuota: tanda.monto,
                          ),
                        );
                      },
                      icon: const Icon(Icons.payments_outlined, size: 16),
                      label: const Text('Pagar', style: TextStyle(fontSize: 12.5)),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    )
                  else
                    TextButton.icon(
                      key: Key('btn_detalle_${tanda.id}'),
                      onPressed: () => _navegarAccion(context),
                      icon: Icon(
                        esCobroHoy ? Icons.account_balance_wallet_outlined : Icons.arrow_forward_rounded,
                        size: 16,
                      ),
                      label: Text(
                        esCobroHoy ? 'Ver mi cobro' : 'Ver detalle',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                      ),
                      style: TextButton.styleFrom(
                        foregroundColor: esCobroHoy ? AppColors.success : AppColors.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetricaItem(String label, String value, {bool isHighlight = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondaryLight,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            color: isHighlight ? AppColors.primary : AppColors.textPrimaryLight,
          ),
        ),
      ],
    );
  }

  Widget _buildEstadoTandaChip(String estado) {
    final normalizado = estado.toUpperCase();
    final Color bgColor;
    final Color textColor;

    switch (normalizado) {
      case 'ACTIVA':
        bgColor = const Color(0xFFE0F2F1);
        textColor = const Color(0xFF00695C);
        break;
      case 'PENDIENTE':
        bgColor = const Color(0xFFFFF8E1);
        textColor = const Color(0xFFF57F17);
        break;
      case 'FINALIZADA':
        bgColor = const Color(0xFFECEFF1);
        textColor = const Color(0xFF455A64);
        break;
      case 'CANCELADA':
        bgColor = const Color(0xFFFFEBEE);
        textColor = const Color(0xFFC62828);
        break;
      default:
        bgColor = const Color(0xFFF5F5F5);
        textColor = AppColors.textSecondaryLight;
    }

    return Container(
      key: Key('chip_estado_${tanda.id}'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        normalizado,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: textColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  Widget _buildExentoCobroChip(String idTanda) {
    return Container(
      key: Key('badge_exento_cobro_$idTanda'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF6EE7B7)),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.celebration_rounded, size: 15, color: Color(0xFF047857)),
          SizedBox(width: 5),
          Text(
            'Hoy cobras · Exento',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF047857),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildIndicadorPagoChip(IndicadorPago indicador, String idTanda) {
    final bool esAlDia = indicador.esAlDia;
    final keyName = esAlDia ? 'badge_pago_al_dia_$idTanda' : 'badge_pago_pendiente_$idTanda';

    final Color bgColor = esAlDia ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0);
    final Color borderColor = esAlDia ? const Color(0xFFA5D6A7) : const Color(0xFFFFCC80);
    final Color contentColor = esAlDia ? const Color(0xFF2E7D32) : const Color(0xFFE65100);
    final IconData icon = esAlDia ? Icons.check_circle_rounded : Icons.schedule_rounded;
    final String label = esAlDia ? 'Al día' : 'Pendiente';

    return Container(
      key: Key(keyName),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: contentColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: contentColor,
            ),
          ),
        ],
      ),
    );
  }
}
