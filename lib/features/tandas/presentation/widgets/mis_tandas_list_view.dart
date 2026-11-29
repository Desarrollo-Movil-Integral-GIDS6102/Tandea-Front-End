import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/routes/route_names.dart';
import 'package:tandea/core/services/app_sync_bus.dart';
import 'package:tandea/features/tandas/domain/entities/tanda_entity.dart';
import 'package:tandea/features/tandas/presentation/providers/tandas_provider.dart';
import 'package:tandea/features/tandas/presentation/widgets/tanda_card_item.dart';

enum _FiltroRapidoTandas { todas, pendientes, alDia, concluidas }

/// Vista de lista reutilizable para "Mis Tandas" que implementa `ListView.builder`
/// con resumen superior intuitivo, filtros rápidos y optimización `Selector` por tarjeta.
class MisTandasListView extends StatefulWidget {
  final String rol; // 'participante' | 'organizador'

  const MisTandasListView({
    super.key,
    required this.rol,
  });

  @override
  State<MisTandasListView> createState() => _MisTandasListViewState();
}

class _MisTandasListViewState extends State<MisTandasListView> {
  GoRouterDelegate? _routerDelegate;
  bool _visible = true;
  _FiltroRapidoTandas _filtro = _FiltroRapidoTandas.todas;

  String get _miRuta => widget.rol == 'organizador' || widget.rol == 'dueno'
      ? RouteNames.tandasOrganizador
      : RouteNames.tandasParticipante;

  @override
  void initState() {
    super.initState();
    AppSyncBus.instance.addListener(_alSincronizar);
    _cargar();
  }

  void _alSincronizar() {
    if (!mounted) return;
    _cargar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delegate = GoRouter.maybeOf(context)?.routerDelegate;
    if (delegate != _routerDelegate) {
      _routerDelegate?.removeListener(_alCambiarRuta);
      _routerDelegate = delegate?..addListener(_alCambiarRuta);
    }
  }

  @override
  void dispose() {
    AppSyncBus.instance.removeListener(_alSincronizar);
    _routerDelegate?.removeListener(_alCambiarRuta);
    super.dispose();
  }

  void _alCambiarRuta() {
    final visible = _routerDelegate?.currentConfiguration.lastOrNull?.matchedLocation == _miRuta;
    if (visible && !_visible) _cargar();
    _visible = visible;
  }

  void _cargar() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<TandasProvider>().fetchMisTandas(rol: widget.rol);
      } catch (_) {}
    });
  }

  bool _cumpleFiltro(TandaEntity t) {
    return switch (_filtro) {
      _FiltroRapidoTandas.todas => true,
      _FiltroRapidoTandas.pendientes =>
        t.indicadorPago.esPendiente && !t.esFinalizada && !t.esCancelada,
      _FiltroRapidoTandas.alDia =>
        t.indicadorPago.esAlDia && !t.esFinalizada && !t.esCancelada,
      _FiltroRapidoTandas.concluidas => t.esFinalizada || t.esCancelada,
    };
  }

  @override
  Widget build(BuildContext context) {
    TandasProvider? provider;
    try {
      provider = context.watch<TandasProvider>();
    } catch (_) {}

    if (provider == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Text(
            'Mis tandas (${widget.rol})',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
        ),
      );
    }

    final activeProvider = provider;
    final isOrganizador = widget.rol == 'organizador' || widget.rol == 'dueno';

    if (activeProvider.isLoading && activeProvider.tandas.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (activeProvider.isError && activeProvider.tandas.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline_rounded, size: 64, color: AppColors.error),
              const SizedBox(height: 16),
              Text(
                'No se pudieron cargar tus tandas',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimaryLight,
                    ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                activeProvider.errorMessage ?? 'Ocurrió un error inesperado al conectar con el servidor.',
                style: const TextStyle(color: AppColors.textSecondaryLight, fontSize: 13),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                key: const Key('btn_reintentar_tandas'),
                onPressed: () => activeProvider.fetchMisTandas(rol: widget.rol),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Reintentar'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (activeProvider.tandas.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => activeProvider.fetchMisTandas(rol: widget.rol),
        color: AppColors.primary,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 48.0),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isOrganizador
                            ? Icons.assignment_ind_outlined
                            : Icons.savings_outlined,
                        size: 46,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      isOrganizador
                          ? 'Aún no administras ninguna tanda'
                          : 'Aún no te has unido a ninguna tanda',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimaryLight,
                          ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      isOrganizador
                          ? 'Crea tu primer grupo de ahorro, define las reglas, los montos y comparte el código de invitación.'
                          : 'Pídele el código de invitación a tu organizador para unirte a un grupo y apartar tu turno.',
                      style: const TextStyle(
                        color: AppColors.textSecondaryLight,
                        fontSize: 13.5,
                        height: 1.4,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 28),
                    ElevatedButton.icon(
                      key: Key(isOrganizador ? 'btn_crear_tanda_empty' : 'btn_unirse_tanda_empty'),
                      onPressed: () {
                        if (isOrganizador) {
                          context.push(RouteNames.crearTanda);
                        } else {
                          context.push(RouteNames.unirseTanda);
                        }
                      },
                      icon: Icon(isOrganizador ? Icons.add_circle_outline_rounded : Icons.vpn_key_rounded),
                      label: Text(isOrganizador ? 'Crear nueva tanda' : 'Ingresar código de tanda'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final indicesVisibles = <int>[
      for (var i = 0; i < activeProvider.tandas.length; i++)
        if (_cumpleFiltro(activeProvider.tandas[i])) i,
    ];
    final porAtender = activeProvider.tandas
        .where((t) => t.indicadorPago.esPendiente && !t.esFinalizada && !t.esCancelada)
        .length;
    final activas = activeProvider.tandas.where((t) => t.esActiva).length;

    return Column(
      children: [
        _BarraResumenYFiltro(
          isOrganizador: isOrganizador,
          activas: activas,
          porAtender: porAtender,
          filtroActual: _filtro,
          onFiltroChanged: (nuevo) => setState(() => _filtro = nuevo),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => activeProvider.fetchMisTandas(rol: widget.rol),
            color: AppColors.primary,
            child: indicesVisibles.isEmpty
                ? ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(32),
                    children: [
                      const SizedBox(height: 40),
                      const Icon(Icons.check_circle_outline_rounded, size: 48, color: AppColors.primary),
                      const SizedBox(height: 12),
                      Text(
                        'No hay tandas en este filtro.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: () => setState(() => _filtro = _FiltroRapidoTandas.todas),
                          child: const Text('Ver todas mis tandas'),
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    key: const Key('list_mis_tandas'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(top: 4.0, bottom: 88.0),
                    itemCount: indicesVisibles.length,
                    itemBuilder: (context, visibleIdx) {
                      final realIndex = indicesVisibles[visibleIdx];
                      final tandaId = activeProvider.tandas[realIndex].id;
                      return Selector<TandasProvider, TandaEntity>(
                        key: ValueKey('selector_tanda_$tandaId'),
                        selector: (_, p) => p.obtenerTandaEn(realIndex),
                        builder: (context, tanda, _) {
                          return TandaCardItem(
                            tanda: tanda,
                            rol: widget.rol,
                          );
                        },
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

class _BarraResumenYFiltro extends StatelessWidget {
  final bool isOrganizador;
  final int activas;
  final int porAtender;
  final _FiltroRapidoTandas filtroActual;
  final ValueChanged<_FiltroRapidoTandas> onFiltroChanged;

  const _BarraResumenYFiltro({
    required this.isOrganizador,
    required this.activas,
    required this.porAtender,
    required this.filtroActual,
    required this.onFiltroChanged,
  });

  @override
  Widget build(BuildContext context) {
    final resumen = porAtender > 0
        ? (isOrganizador
            ? 'Tienes $porAtender ${porAtender == 1 ? 'tanda con pagos por revisar' : 'tandas con pagos por revisar'}'
            : 'Tienes $porAtender ${porAtender == 1 ? 'pago pendiente en este turno' : 'tandas con pago pendiente'}')
        : (activas > 0
            ? '¡Todo en orden! Tus tandas activas están al corriente'
            : 'Consulta o administra tus grupos de ahorro');

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                porAtender > 0 ? Icons.notifications_active_outlined : Icons.verified_outlined,
                size: 18,
                color: porAtender > 0 ? AppColors.warning : AppColors.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  resumen,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _ChipFiltro(
                  label: 'Todas',
                  activo: filtroActual == _FiltroRapidoTandas.todas,
                  onTap: () => onFiltroChanged(_FiltroRapidoTandas.todas),
                ),
                const SizedBox(width: 8),
                _ChipFiltro(
                  label: porAtender > 0 ? 'Por atender ($porAtender)' : 'Por atender',
                  activo: filtroActual == _FiltroRapidoTandas.pendientes,
                  onTap: () => onFiltroChanged(_FiltroRapidoTandas.pendientes),
                ),
                const SizedBox(width: 8),
                _ChipFiltro(
                  label: 'Corriente',
                  activo: filtroActual == _FiltroRapidoTandas.alDia,
                  onTap: () => onFiltroChanged(_FiltroRapidoTandas.alDia),
                ),
                const SizedBox(width: 8),
                _ChipFiltro(
                  label: 'Concluidas',
                  activo: filtroActual == _FiltroRapidoTandas.concluidas,
                  onTap: () => onFiltroChanged(_FiltroRapidoTandas.concluidas),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChipFiltro extends StatelessWidget {
  final String label;
  final bool activo;
  final VoidCallback onTap;

  const _ChipFiltro({
    required this.label,
    required this.activo,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
        decoration: BoxDecoration(
          color: activo ? AppColors.primary : AppColors.backgroundLight,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: activo ? AppColors.primary : AppColors.border),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: activo ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
