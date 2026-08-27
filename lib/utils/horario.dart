/// Lógica pura de horarios usada por el Inicio dinámico.
///
/// Está separada de la interfaz para poder probarla con pruebas
/// unitarias sin necesidad de levantar Flutter.
library;

const codigosDia = ['LUN', 'MAR', 'MIE', 'JUE', 'VIE', 'SAB'];

const nombresDia = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo'
];

/// Convierte "HH:mm" o "HH:mm:ss" a minutos desde medianoche.
/// Devuelve null si el formato no es válido.
int? minutosDe(String valor) {
  final partes = valor.trim().split(':');
  if (partes.length < 2) return null;
  final h = int.tryParse(partes[0].trim());
  final m = int.tryParse(partes[1].trim());
  if (h == null || m == null) return null;
  if (h < 0 || h > 23 || m < 0 || m > 59) return null;
  return h * 60 + m;
}

/// Recorta "08:00:00" a "08:00". Cadenas cortas pasan intactas.
String horaCorta(String valor) {
  final s = valor.trim();
  return s.length >= 5 ? s.substring(0, 5) : s;
}

/// Saludo según la hora del día.
/// Madrugada y noche tardía -> "Buenas noches".
String saludoSegunHora(DateTime ahora) {
  final h = ahora.hour;
  if (h >= 19 || h < 6) return 'Buenas noches';
  if (h < 12) return 'Buenos días';
  return 'Buenas tardes';
}

/// Indica si una programación con [diasSemana] (ej: "LUN", "LUN-MIE")
/// cae en la [fecha] dada. Los domingos no hay clases.
bool coincideDia(String diasSemana, DateTime fecha) {
  if (fecha.weekday == DateTime.sunday) return false;
  final codigo = codigosDia[fecha.weekday - 1];
  return diasSemana.toUpperCase().contains(codigo);
}

/// "hoy", "mañana" o el nombre del día ("el viernes").
String etiquetaDiaRelativa(DateTime referencia, DateTime fecha) {
  final hoy = DateTime(referencia.year, referencia.month, referencia.day);
  final objetivo = DateTime(fecha.year, fecha.month, fecha.day);
  final offset = objetivo.difference(hoy).inDays;
  if (offset <= 0) return 'hoy';
  if (offset == 1) return 'mañana';
  return 'el ${nombresDia[fecha.weekday - 1]}';
}
