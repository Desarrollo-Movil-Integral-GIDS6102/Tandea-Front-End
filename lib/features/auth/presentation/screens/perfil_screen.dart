import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/routes/route_names.dart';
import 'package:tandea/core/widgets/primary_button.dart';
import 'package:tandea/features/auth/domain/entities/user_entity.dart';
import 'package:tandea/features/auth/domain/repositories/perfil_repository.dart';
import 'package:tandea/features/auth/presentation/providers/auth_provider.dart';
import 'package:tandea/features/auth/presentation/providers/perfil_provider.dart';
import 'package:tandea/features/notificaciones/presentation/providers/notificacion_provider.dart';

/// Gestión del perfil: editar datos personales, cambiar contraseña, políticas y baja lógica.
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  Future<void> _cerrarSesion(BuildContext context) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Cerrar sesión?'),
        content: const Text('Tendrás que volver a iniciar sesión para usar Tandea.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          ElevatedButton(
            key: const Key('btn_confirmar_cerrar_sesion'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;
    await context.read<AuthProvider>().logout();
    if (!context.mounted) return;
    context.read<NotificacionProvider>().limpiar();
    context.go(RouteNames.welcome);
  }

  void _mostrarPoliticas(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _PoliticasPrivacidadSheet(),
    );
  }

  Future<void> _eliminarCuenta(BuildContext context) async {
    final provider = context.read<PerfilProvider>();
    final elegibilidad = await provider.verificarEliminacion();
    if (!context.mounted) return;

    if (elegibilidad != null && elegibilidad.tandasPendientes.isNotEmpty) {
      await showDialog<void>(
        context: context,
        builder: (_) => _BloqueoTandasPendientesDialog(
          pendientes: elegibilidad.tandasPendientes,
        ),
      );
      return;
    }

    final password = await showDialog<String>(
      context: context,
      builder: (_) => _EliminarCuentaDialog(
        diasRetencion: elegibilidad?.diasRetencion ?? 30,
      ),
    );
    if (password == null || !context.mounted) return;

    final ok = await provider.eliminarCuenta(password);
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(provider.errorMessage ?? 'No se pudo eliminar la cuenta'),
        backgroundColor: AppColors.error,
      ));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    await context.read<AuthProvider>().logout();
    if (!context.mounted) return;
    context.read<NotificacionProvider>().limpiar();
    context.go(RouteNames.welcome);
    messenger.showSnackBar(const SnackBar(
      content: Text('Tu cuenta pasó a baja lógica (retención de 30 días).'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PerfilProvider>();
    final perfil = provider.perfil;

    return Scaffold(
      backgroundColor: AppColors.backgroundLight,
      appBar: AppBar(title: const Text('Mi perfil')),
      body: SafeArea(
        child: perfil == null
            ? Center(
                child: provider.cargando
                    ? const CircularProgressIndicator(color: AppColors.primary)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(provider.errorMessage ?? 'No se pudo cargar tu perfil.'),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: provider.cargar,
                            child: const Text('Reintentar'),
                          ),
                          TextButton(
                            onPressed: () => _cerrarSesion(context),
                            child: const Text('Cerrar sesión'),
                          ),
                        ],
                      ),
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  _Encabezado(perfil: perfil),
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Datos personales',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 14),
                          _FormularioPerfil(key: ValueKey(perfil), perfil: perfil),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Card(
                    child: Column(
                      children: [
                        ListTile(
                          key: const Key('btn_ir_cambiar_password'),
                          leading: const Icon(Icons.lock_reset_rounded, color: AppColors.primary),
                          title: const Text('Cambiar contraseña'),
                          subtitle: const Text('Te enviaremos un código de 6 dígitos a tu correo'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push(RouteNames.cambiarPassword, extra: perfil.email),
                        ),
                        const Divider(height: 1),
                        ListTile(
                          key: const Key('btn_politica_privacidad'),
                          leading: const Icon(Icons.privacy_tip_outlined, color: AppColors.primary),
                          title: const Text('Privacidad y retención de datos'),
                          subtitle: const Text('Cómo protegemos tu cuenta y tus tandas'),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => _mostrarPoliticas(context),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  OutlinedButton.icon(
                    key: const Key('btn_cerrar_sesion'),
                    onPressed: () => _cerrarSesion(context),
                    icon: const Icon(Icons.logout_rounded),
                    label: const Text('Cerrar sesión'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: const BorderSide(color: AppColors.error),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                  if (perfil.rol != 'admin_global') ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      key: const Key('btn_eliminar_cuenta'),
                      onPressed: provider.verificandoEliminacion
                          ? null
                          : () => _eliminarCuenta(context),
                      icon: provider.verificandoEliminacion
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.error),
                            )
                          : const Icon(Icons.delete_outline_rounded),
                      label: const Text('Eliminar mi cuenta'),
                      style: TextButton.styleFrom(foregroundColor: AppColors.error),
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}

/// Modal informativo cuando el usuario aún tiene tandas pendientes o en curso.
class _BloqueoTandasPendientesDialog extends StatelessWidget {
  final List<TandaPendienteEliminacion> pendientes;

  const _BloqueoTandasPendientesDialog({required this.pendientes});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('dialogo_bloqueo_eliminacion'),
      icon: const Icon(Icons.shield_outlined, color: AppColors.warning, size: 38),
      title: const Text('Tienes tandas en curso'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Por seguridad de todos los integrantes, no es posible eliminar tu perfil mientras participes u organices tandas sin concluir:',
              style: TextStyle(fontSize: 13.5, height: 1.35),
            ),
            const SizedBox(height: 12),
            for (final t in pendientes)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.savings_outlined, size: 18, color: AppColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.nombre,
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5),
                          ),
                          Text(
                            'Rol: ${t.rol} · Estado: ${t.status}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 6),
            const Text(
              'En cuanto todas tus tandas hayan finalizado o concluido podrás dar de baja tu perfil.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Entendido'),
        ),
      ],
    );
  }
}

/// Diálogo que explica la baja lógica con retención de 30 días y pide la contraseña.
class _EliminarCuentaDialog extends StatefulWidget {
  final int diasRetencion;

  const _EliminarCuentaDialog({this.diasRetencion = 30});

  @override
  State<_EliminarCuentaDialog> createState() => _EliminarCuentaDialogState();
}

class _EliminarCuentaDialogState extends State<_EliminarCuentaDialog> {
  final _password = TextEditingController();
  bool _oculta = true;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('¿Eliminar tu cuenta?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Así funciona la baja de tu perfil:',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text('• Tu sesión se cierra al instante y se bloquea el acceso a la cuenta.'),
            const SizedBox(height: 4),
            Text(
              '• Aplicamos baja lógica con retención de ${widget.diasRetencion} días por seguridad y auditoría; después tus datos personales se anonimizan de forma irreversible.',
            ),
            const SizedBox(height: 4),
            const Text(
              '• Las tandas ya concluidas y su historial no se borran, para proteger las cuentas de los demás participantes.',
            ),
            const SizedBox(height: 16),
            TextField(
              key: const Key('campo_eliminar_password'),
              controller: _password,
              obscureText: _oculta,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Confirma con tu contraseña',
                suffixIcon: IconButton(
                  icon: Icon(_oculta ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                  onPressed: () => setState(() => _oculta = !_oculta),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        ElevatedButton(
          key: const Key('btn_confirmar_eliminar_cuenta'),
          onPressed: _password.text.isEmpty ? null : () => Navigator.pop(context, _password.text),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.error,
            foregroundColor: Colors.white,
          ),
          child: const Text('Eliminar definitivamente'),
        ),
      ],
    );
  }
}

class _PoliticasPrivacidadSheet extends StatelessWidget {
  const _PoliticasPrivacidadSheet();

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      maxChildSize: 0.92,
      minChildSize: 0.5,
      builder: (ctx, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'Política de privacidad y baja de cuenta',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          const Text(
            'Actualizado el 28 de noviembre de 2026',
            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 18),
          const _PuntoPolitica(
            icono: Icons.shield_outlined,
            titulo: 'Condición sin tandas pendientes',
            descripcion:
                'No puedes eliminar tu perfil mientras tengas una tanda pendiente, activa o suspendida (ya sea porque participas en ella o porque la organizaste). Una vez que todas tus tandas concluyan, podrás solicitar la baja.',
          ),
          const _PuntoPolitica(
            icono: Icons.timer_outlined,
            titulo: 'Baja lógica con retención de 30 días',
            descripcion:
                'Al confirmar la eliminación, tu sesión se cierra de inmediato, se eliminan las notificaciones push y el acceso queda bloqueado. Tu cuenta permanece en retención lógica durante 30 días por seguridad y auditoría; cumplido ese plazo, tu nombre y correo se anonimizan definitivamente.',
          ),
          const _PuntoPolitica(
            icono: Icons.history_edu_rounded,
            titulo: 'Conservación de tandas e historial',
            descripcion:
                'Las tandas creadas o concluidas y su historial de pagos, entregas y comprobantes nunca se borran, manteniéndose asociados a un registro anónimo para no afectar a los demás integrantes.',
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }
}

class _PuntoPolitica extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String descripcion;

  const _PuntoPolitica({
    required this.icono,
    required this.titulo,
    required this.descripcion,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icono, color: AppColors.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5)),
                const SizedBox(height: 4),
                Text(
                  descripcion,
                  style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Encabezado extends StatelessWidget {
  final UserEntity perfil;

  const _Encabezado({required this.perfil});

  @override
  Widget build(BuildContext context) {
    final inicial = perfil.nombre.isNotEmpty ? perfil.nombre[0].toUpperCase() : '?';
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primaryDark, AppColors.primary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: Colors.white.withValues(alpha: 0.2),
            child: Text(
              inicial,
              style: const TextStyle(fontSize: 28, color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  perfil.nombreCompleto,
                  key: const Key('perfil_nombre_completo'),
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  perfil.email,
                  style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                ),
                if (perfil.rol == 'admin_global') ...[
                  const SizedBox(height: 6),
                  Container(
                    key: const Key('perfil_badge_admin'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'Administrador Global',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FormularioPerfil extends StatefulWidget {
  final UserEntity perfil;

  const _FormularioPerfil({super.key, required this.perfil});

  @override
  State<_FormularioPerfil> createState() => _FormularioPerfilState();
}

class _FormularioPerfilState extends State<_FormularioPerfil> {
  final _formKey = GlobalKey<FormState>();
  late final _nombre = TextEditingController(text: widget.perfil.nombre);
  late final _apellido = TextEditingController(text: widget.perfil.apellido ?? '');
  late final _edad = TextEditingController(text: widget.perfil.edad?.toString() ?? '');
  late final _genero = TextEditingController(text: widget.perfil.genero ?? '');

  @override
  void dispose() {
    _nombre.dispose();
    _apellido.dispose();
    _edad.dispose();
    _genero.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    final provider = context.read<PerfilProvider>();
    final ok = await provider.guardar(
      nombre: _nombre.text,
      apellido: _apellido.text,
      edad: int.tryParse(_edad.text.trim()),
      genero: _genero.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(ok ? 'Perfil actualizado' : provider.errorMessage ?? 'No se pudo guardar'),
      backgroundColor: ok ? AppColors.success : AppColors.error,
    ));
  }

  static String? _requerido(String? v, String campo) =>
      (v == null || v.trim().isEmpty) ? '$campo es requerido' : null;

  @override
  Widget build(BuildContext context) {
    final guardando = context.select<PerfilProvider, bool>((p) => p.guardando);

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            key: const Key('campo_perfil_nombre'),
            controller: _nombre,
            decoration: const InputDecoration(labelText: 'Nombre'),
            textCapitalization: TextCapitalization.words,
            validator: (v) => _requerido(v, 'El nombre'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('campo_perfil_apellido'),
            controller: _apellido,
            decoration: const InputDecoration(labelText: 'Apellido'),
            textCapitalization: TextCapitalization.words,
            validator: (v) => _requerido(v, 'El apellido'),
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('campo_perfil_edad'),
            controller: _edad,
            decoration: const InputDecoration(labelText: 'Edad (opcional)'),
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            validator: (v) {
              final edad = int.tryParse(v?.trim() ?? '');
              if (v != null && v.trim().isNotEmpty && (edad == null || edad < 18)) {
                return 'Debes ser mayor de edad';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('campo_perfil_genero'),
            controller: _genero,
            decoration: const InputDecoration(labelText: 'Género (opcional)'),
          ),
          const SizedBox(height: 8),
          TextFormField(
            initialValue: widget.perfil.email,
            enabled: false,
            decoration: const InputDecoration(
              labelText: 'Correo',
              helperText: 'El correo no se puede cambiar',
            ),
          ),
          const SizedBox(height: 20),
          PrimaryButton(
            key: const Key('btn_guardar_perfil'),
            text: 'Guardar cambios',
            isLoading: guardando,
            onPressed: guardando ? null : _guardar,
          ),
        ],
      ),
    );
  }
}
