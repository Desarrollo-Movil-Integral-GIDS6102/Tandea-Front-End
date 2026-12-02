import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tandea/core/constants/app_colors.dart';
import 'package:tandea/core/utils/jwt_payload.dart';
import 'package:tandea/features/admin/domain/entities/admin_usuario_entity.dart';
import 'package:tandea/features/admin/presentation/providers/admin_provider.dart';
import 'package:tandea/features/auth/presentation/providers/auth_provider.dart';
import 'package:tandea/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:tandea/injection/injection.dart';

/// Gestión de cuentas con rol Administrador Global (`admin_global`):
/// listado, búsqueda, creación con envío de contraseña aleatoria por correo
/// y activación/desactivación de otros administradores.
class AdminAdministradoresScreen extends StatefulWidget {
  const AdminAdministradoresScreen({super.key});

  @override
  State<AdminAdministradoresScreen> createState() =>
      _AdminAdministradoresScreenState();
}

class _AdminAdministradoresScreenState
    extends State<AdminAdministradoresScreen> {
  bool _cargaInicialRealizada = false;
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  AuthSessionProvider? _obtenerSesion(BuildContext context) {
    try {
      return Provider.of<AuthSessionProvider>(context, listen: false);
    } catch (_) {
      if (sl.isRegistered<AuthSessionProvider>()) {
        return sl<AuthSessionProvider>();
      }
      return null;
    }
  }

  int? _obtenerIdAdminActual(BuildContext context) {
    try {
      final auth = Provider.of<AuthProvider>(context, listen: false);
      final idDesdeUser = int.tryParse(auth.currentUser?.id ?? '');
      if (idDesdeUser != null) return idDesdeUser;
    } catch (_) {
      if (sl.isRegistered<AuthProvider>()) {
        final idDesdeUser = int.tryParse(sl<AuthProvider>().currentUser?.id ?? '');
        if (idDesdeUser != null) return idDesdeUser;
      }
    }

    final token = _obtenerSesion(context)?.token;
    if (token != null && token.isNotEmpty) {
      final payload = leerPayloadJwt(token);
      final sub = payload?['sub'];
      if (sub is num) return sub.toInt();
      if (sub is String) return int.tryParse(sub);
    }
    return null;
  }

  AdminProvider? _obtenerAdminProvider(BuildContext context, {bool listen = true}) {
    try {
      return Provider.of<AdminProvider>(context, listen: listen);
    } catch (_) {
      return null;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cargaInicialRealizada) {
      _cargaInicialRealizada = true;
      final esAdmin = _obtenerSesion(context)?.isAdminGlobal ?? false;
      final provider = _obtenerAdminProvider(context, listen: false);
      if (esAdmin && provider != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            provider.cargarAdministradores();
          }
        });
      }
    }
  }

  void _onSearchChanged(String value, AdminProvider provider) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        provider.aplicarBusquedaAdministradores(value);
      }
    });
  }

  Future<void> _mostrarDialogoAgregarAdmin(
    BuildContext context,
    AdminProvider provider,
  ) async {
    final resultado = await showDialog<_DatosNuevoAdmin>(
      context: context,
      builder: (_) => const _DialogoAgregarAdmin(),
    );

    if (resultado == null || !context.mounted) return;

    final exito = await provider.crearAdministrador(
      name: resultado.name,
      lastName: resultado.lastName,
      email: resultado.email,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: exito ? AppColors.success : AppColors.error,
        content: Text(
          exito
              ? 'Administrador creado. Se envió una contraseña aleatoria a ${resultado.email}.'
              : (provider.errorAdministradores ??
                  'No se pudo crear el administrador.'),
        ),
      ),
    );
  }

  Future<void> _confirmarCambioEstado(
    BuildContext context,
    AdminProvider provider,
    AdminUsuarioEntity admin,
  ) async {
    final nuevoEstado = !admin.active;
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('dialog_cambiar_estado_admin'),
        title: Text(
          nuevoEstado ? 'Reactivar administrador' : 'Desactivar administrador',
        ),
        content: Text(
          nuevoEstado
              ? '¿Deseas reactivar la cuenta de ${admin.nombreCompleto} (${admin.email})?'
              : '¿Deseas desactivar a ${admin.nombreCompleto} (${admin.email})? Ya no podrá iniciar sesión hasta que sea reactivado.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancelar'),
          ),
          ElevatedButton(
            key: const Key('btn_confirmar_cambio_estado_admin'),
            style: ElevatedButton.styleFrom(
              backgroundColor: nuevoEstado ? AppColors.primary : AppColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(nuevoEstado ? 'Reactivar' : 'Desactivar'),
          ),
        ],
      ),
    );

    if (confirmado != true || !context.mounted) return;

    final exito = await provider.cambiarEstadoAdministrador(
      admin.idUser,
      active: nuevoEstado,
    );

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: exito ? AppColors.success : AppColors.error,
        content: Text(
          exito
              ? (nuevoEstado
                  ? 'Administrador ${admin.nombreCompleto} reactivado.'
                  : 'Administrador ${admin.nombreCompleto} desactivado.')
              : (provider.errorAdministradores ??
                  'No se pudo actualizar el estado del administrador.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = _obtenerAdminProvider(context);
    final idActual = _obtenerIdAdminActual(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Administradores'),
        elevation: 0,
        actions: [
          if (provider != null)
            IconButton(
              key: const Key('btn_refrescar_admins'),
              tooltip: 'Refrescar administradores',
              icon: const Icon(Icons.refresh),
              onPressed: provider.isLoadingAdministradores
                  ? null
                  : () => provider.cargarAdministradores(
                        q: provider.searchAdminsQuery.isEmpty
                            ? null
                            : provider.searchAdminsQuery,
                      ),
            ),
        ],
      ),
      floatingActionButton: provider == null
          ? null
          : FloatingActionButton.extended(
              key: const Key('fab_agregar_admin'),
              onPressed: provider.isCreandoAdmin
                  ? null
                  : () => _mostrarDialogoAgregarAdmin(context, provider),
              icon: provider.isCreandoAdmin
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Agregar admin'),
            ),
      body: provider == null
          ? const Center(child: Text('Administración de cuentas globales'))
          : RefreshIndicator(
              onRefresh: () => provider.cargarAdministradores(
                q: provider.searchAdminsQuery.isEmpty
                    ? null
                    : provider.searchAdminsQuery,
              ),
              child: ListView(
                key: const Key('admin_admins_scroll'),
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.22),
                      ),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.mark_email_read_outlined,
                          color: AppColors.primary,
                          size: 22,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Al agregar un administrador se genera una contraseña temporal aleatoria y se envía automáticamente a su correo. Después podrá cambiarla desde Perfil.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('admin_admins_search_bar'),
                    controller: _searchController,
                    onChanged: (v) => _onSearchChanged(v, provider),
                    decoration: InputDecoration(
                      hintText: 'Buscar administrador por nombre o correo...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty ||
                              provider.searchAdminsQuery.isNotEmpty
                          ? IconButton(
                              key: const Key('btn_clear_search_admins'),
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _debounceTimer?.cancel();
                                _searchController.clear();
                                provider.aplicarBusquedaAdministradores('');
                              },
                            )
                          : null,
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (provider.isLoadingAdministradores &&
                      provider.administradores.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: CircularProgressIndicator(
                          key: Key('admin_admins_loading'),
                        ),
                      ),
                    )
                  else if (provider.errorAdministradores != null &&
                      provider.administradores.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.error_outline,
                            size: 48,
                            color: AppColors.error,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            provider.errorAdministradores!,
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 12),
                          ElevatedButton.icon(
                            onPressed: provider.cargarAdministradores,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    )
                  else if (provider.administradoresFiltrados.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(32),
                      child: Center(
                        child: Text(
                          'No se encontraron administradores',
                          key: Key('admin_admins_vacio'),
                        ),
                      ),
                    )
                  else
                    Column(
                      key: const Key('admin_lista_administradores'),
                      children: [
                        for (final admin in provider.administradoresFiltrados)
                          _TarjetaAdministrador(
                            admin: admin,
                            esCuentaActual:
                                idActual != null && admin.idUser == idActual,
                            onCambiarEstado: () =>
                                _confirmarCambioEstado(context, provider, admin),
                          ),
                      ],
                    ),
                ],
              ),
            ),
    );
  }
}

class _TarjetaAdministrador extends StatelessWidget {
  final AdminUsuarioEntity admin;
  final bool esCuentaActual;
  final VoidCallback onCambiarEstado;

  const _TarjetaAdministrador({
    required this.admin,
    required this.esCuentaActual,
    required this.onCambiarEstado,
  });

  @override
  Widget build(BuildContext context) {
    final inicial =
        admin.name.isNotEmpty ? admin.name[0].toUpperCase() : 'A';
    final colorEstado = admin.active ? AppColors.success : AppColors.error;

    return Card(
      key: Key('admin_item_${admin.idUser}'),
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: AppColors.primary.withValues(alpha: 0.12),
              foregroundColor: AppColors.primary,
              child: Text(
                inicial,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          admin.nombreCompleto,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (esCuentaActual) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text(
                            'Tú',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    admin.email,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: colorEstado.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: colorEstado.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Text(
                      admin.active ? 'Activo' : 'Inactivo',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: colorEstado,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (!esCuentaActual)
              OutlinedButton(
                key: Key('btn_estado_admin_${admin.idUser}'),
                style: OutlinedButton.styleFrom(
                  foregroundColor:
                      admin.active ? AppColors.error : AppColors.primary,
                  side: BorderSide(
                    color: admin.active ? AppColors.error : AppColors.primary,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                onPressed: onCambiarEstado,
                child: Text(admin.active ? 'Desactivar' : 'Reactivar'),
              ),
          ],
        ),
      ),
    );
  }
}

class _DatosNuevoAdmin {
  final String name;
  final String lastName;
  final String email;

  const _DatosNuevoAdmin({
    required this.name,
    required this.lastName,
    required this.email,
  });
}

class _DialogoAgregarAdmin extends StatefulWidget {
  const _DialogoAgregarAdmin();

  @override
  State<_DialogoAgregarAdmin> createState() => _DialogoAgregarAdminState();
}

class _DialogoAgregarAdminState extends State<_DialogoAgregarAdmin> {
  final _formKey = GlobalKey<FormState>();
  final _nombreController = TextEditingController();
  final _apellidoController = TextEditingController();
  final _correoController = TextEditingController();

  @override
  void dispose() {
    _nombreController.dispose();
    _apellidoController.dispose();
    _correoController.dispose();
    super.dispose();
  }

  void _enviar() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      _DatosNuevoAdmin(
        name: _nombreController.text.trim(),
        lastName: _apellidoController.text.trim(),
        email: _correoController.text.trim().toLowerCase(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('dialog_agregar_admin'),
      title: const Text('Nuevo administrador'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Se enviará una contraseña aleatoria a su correo electrónico. Podrá cambiarla después desde su perfil.',
                style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('input_admin_nombre'),
                controller: _nombreController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'El nombre es requerido' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('input_admin_apellido'),
                controller: _apellidoController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Apellido',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'El apellido es requerido'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('input_admin_correo'),
                controller: _correoController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Correo electrónico',
                  hintText: 'ejemplo@tandea.com',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final texto = v?.trim() ?? '';
                  if (texto.isEmpty) return 'El correo es requerido';
                  final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                  if (!emailRegex.hasMatch(texto)) {
                    return 'Ingresa un correo válido';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('btn_cancelar_crear_admin'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          key: const Key('btn_confirmar_crear_admin'),
          onPressed: _enviar,
          icon: const Icon(Icons.send_rounded, size: 18),
          label: const Text('Crear y enviar'),
        ),
      ],
    );
  }
}
