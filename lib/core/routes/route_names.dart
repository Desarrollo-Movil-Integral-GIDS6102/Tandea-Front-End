class RouteNames {
  static const String initial = '/';
  static const String welcome = '/welcome';
  static const String login = '/login';
  static const String register = '/register';
  static const String recuperarPassword = '/recuperar-password';

  static const String tandas = '/tandas';
  static const String tandasParticipante = '/tandas/participante';
  static const String tandasOrganizador = '/tandas/organizador';
  static const String crearTanda = '/tandas/crear';
  static const String unirseTanda = '/tandas/unirse';
  static const String seleccionarNumero = '/tandas/seleccionar-numero';
  static const String compartirCodigo = '/tandas/compartir';
  static const String tandaDetail = '/tandas/detalle/:id';
  static String tandaDetalle(String id) => '/tandas/detalle/$id';
  static const String seguimientoTanda = '/tandas/:id/seguimiento';

  static String seguimientoTandaDe(String idTanda) => '/tandas/$idTanda/seguimiento';
  static const String historialTanda = '/tandas/:id/historial';
  static String historialTandaDe(String idTanda) => '/tandas/$idTanda/historial';

  static const String pagos = '/pagos';
  static const String registrarPago = '/pagos/nuevo';
  static const String revisarPago = '/pagos/:id/revisar';

  static String revisarPagoDe(int idPayment) => '/pagos/$idPayment/revisar';

  static const String entregas = '/entregas';
  static const String registrarEntrega = '/entregas/nueva';
  static const String entregaDetail = '/entregas/:id';

  static String entregaDetalle(int idPayout) => '/entregas/$idPayout';

  static const String notificaciones = '/notificaciones';

  static const String perfil = '/perfil';
  static const String cambiarPassword = '/perfil/password';

  static const String admin = '/admin';
  static const String adminAdministradores = '/admin/administradores';
  static const String adminPerfil = '/admin/perfil';
  static const String adminUsuarios = '/admin/usuarios';
  static const String adminTandas = '/admin/tandas';
  static const String adminDisputaDetail = '/admin/disputas/:id';
  static String adminDisputaDetalle(int idDispute) => '/admin/disputas/$idDispute';
}
