import 'package:flutter_test/flutter_test.dart';
import 'package:classcontrol_app/utils/horario.dart';

void main() {
  group('minutosDe', () {
    test('convierte HH:mm correctamente', () {
      expect(minutosDe('08:30'), 8 * 60 + 30);
      expect(minutosDe('00:00'), 0);
      expect(minutosDe('23:59'), 23 * 60 + 59);
    });

    test('acepta formato con segundos', () {
      expect(minutosDe('14:05:00'), 14 * 60 + 5);
    });

    test('devuelve null en formatos inválidos', () {
      expect(minutosDe('sin-hora'), isNull);
      expect(minutosDe('12'), isNull);
      expect(minutosDe('ab:cd'), isNull);
      expect(minutosDe('25:00'), isNull); // hora fuera de rango
      expect(minutosDe('10:99'), isNull); // minutos fuera de rango
      expect(minutosDe(''), isNull);
    });
  });

  group('horaCorta', () {
    test('recorta a HH:mm', () {
      expect(horaCorta('08:30:00'), '08:30');
      expect(horaCorta('17:45'), '17:45');
    });

    test('mantiene cadenas cortas', () {
      expect(horaCorta('8:5'), '8:5');
      expect(horaCorta(''), '');
    });
  });

  group('saludoSegunHora', () {
    DateTime con(int hora) => DateTime(2026, 8, 23, hora);

    test('mañana', () {
      expect(saludoSegunHora(con(6)), 'Buenos días');
      expect(saludoSegunHora(con(11)), 'Buenos días');
    });

    test('tarde', () {
      expect(saludoSegunHora(con(12)), 'Buenas tardes');
      expect(saludoSegunHora(con(18)), 'Buenas tardes');
    });

    test('noche', () {
      expect(saludoSegunHora(con(19)), 'Buenas noches');
      expect(saludoSegunHora(con(23)), 'Buenas noches');
      expect(saludoSegunHora(con(0)), 'Buenas noches');
    });
  });

  group('coincideDia', () {
    // 2026-08-24 es lunes; 2026-08-29 es sábado; 2026-08-30 es domingo.
    final lunes = DateTime(2026, 8, 24);
    final sabado = DateTime(2026, 8, 29);
    final domingo = DateTime(2026, 8, 30);

    test('coincide con el código del día', () {
      expect(coincideDia('LUN', lunes), isTrue);
      expect(coincideDia('lun', lunes), isTrue); // insensible a mayúsculas
      expect(coincideDia('SAB', sabado), isTrue);
      expect(coincideDia('LUN-MIE-VIE', lunes), isTrue);
    });

    test('no coincide con otro día', () {
      expect(coincideDia('MAR', lunes), isFalse);
      expect(coincideDia('', lunes), isFalse);
    });

    test('los domingos nunca hay clases', () {
      expect(coincideDia('DOM', domingo), isFalse);
      expect(coincideDia('LUN-SAB-DOM', domingo), isFalse);
    });
  });

  group('etiquetaDiaRelativa', () {
    final hoy = DateTime(2026, 8, 23);

    test('"hoy" para el mismo día o el pasado', () {
      expect(etiquetaDiaRelativa(hoy, DateTime(2026, 8, 23)), 'hoy');
      expect(etiquetaDiaRelativa(hoy, DateTime(2026, 8, 20)), 'hoy');
    });

    test('"mañana" para el día siguiente', () {
      expect(etiquetaDiaRelativa(hoy, DateTime(2026, 8, 24)), 'mañana');
    });

    test('nombre del día para fechas lejanas', () {
      expect(etiquetaDiaRelativa(hoy, DateTime(2026, 8, 28)), 'el viernes');
      expect(etiquetaDiaRelativa(hoy, DateTime(2026, 8, 29)), 'el sábado');
    });
  });
}
