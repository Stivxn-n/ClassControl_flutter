/// Reglas únicas de permisos de la aplicación.
///
/// Solo el administrador puede modificar información. Coordinadores,
/// instructores y aprendices tienen acceso de consulta.
bool esAdministrador(String rol) {
  final valor = rol.trim().toLowerCase();
  return valor == 'admin' || valor == 'administrador';
}

bool esInstructor(String rol) => rol.trim().toLowerCase() == 'instructor';

bool esAprendiz(String rol) => rol.trim().toLowerCase() == 'aprendiz';
