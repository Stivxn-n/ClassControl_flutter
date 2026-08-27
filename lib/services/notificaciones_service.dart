import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Recordatorios locales: avisa 15 minutos antes de cada clase del día.
///
/// Todo el servicio es "a prueba de fallos": si las notificaciones no
/// están disponibles (permiso denegado, dispositivo sin soporte, etc.)
/// la aplicación sigue funcionando con normalidad.
class NotificacionesService {
  NotificacionesService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _iniciado = false;

  static Future<void> _asegurarIniciado() async {
    if (_iniciado) return;
    const ajustes = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(ajustes);

    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    try {
      await android?.requestNotificationsPermission();
      await android?.requestExactAlarmsPermission();
    } catch (_) {}

    tzdata.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('America/Bogota'));
    } catch (_) {
      // Zona por defecto (UTC) si la lista no está disponible.
    }

    _iniciado = true;
  }

  /// Programa un recordatorio por cada clase cuyo aviso aún esté pendiente.
  /// [clases] trae (titulo, cuerpo, momentoDelAviso).
  static Future<void> programarRecordatorios(
      List<({String titulo, String cuerpo, DateTime momento})> clases) async {
    try {
      await _asegurarIniciado();
      await _plugin.cancelAll();
      final ahora = DateTime.now();
      for (final clase in clases) {
        if (!clase.momento.isAfter(ahora)) continue;
        final id =
            clase.momento.millisecondsSinceEpoch ~/ 1000 % 2147483646 + 1;
        await _plugin.zonedSchedule(
          id,
          clase.titulo,
          clase.cuerpo,
          tz.TZDateTime.from(clase.momento, tz.local),
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'recordatorio_clases',
              'Recordatorio de clases',
              channelDescription: 'Avisa 15 minutos antes de cada clase.',
              importance: Importance.high,
              priority: Priority.high,
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    } catch (_) {
      // Nunca romper la app por un fallo de notificaciones.
    }
  }
}
