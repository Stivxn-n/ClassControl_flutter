import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_client.dart';
import '../services/role_permissions.dart';
import '../widgets/remote_crud_screen.dart';

class AmbientesScreen extends StatelessWidget {
  final String rol;
  const AmbientesScreen({super.key, required this.rol});

  /// Estado administrativo guardado en BD (Disponible/Mantenimiento/
  /// Inhabilitado). 'Ocupado' se calcula aparte con las programaciones.
  static String estadoGuardado(Map<String, dynamic> ambiente) {
    final e = '${ambiente['estado'] ?? 'Disponible'}';
    return (e == 'Mantenimiento' || e == 'Inhabilitado') ? e : 'Disponible';
  }

  @override
  Widget build(BuildContext context) => RemoteCrudScreen(
        rol: rol,
        paginaActual: 'ambientes',
        title: 'Gestión de Ambientes',
        subtitle: 'Consulta capacidad, sede y disponibilidad de cada ambiente.',
        listEndpoint: '/ConsultarAmbientes',
        createEndpoint: '/RegistrarAmbiente',
        updateEndpoint: '/ActualizarAmbiente',
        deleteEndpoint: '/EliminarAmbiente',
        extraListEndpoints: const [
          '/ConsultarProgramaciones',
          '/ConsultarSedes'
        ],
        quickFilters: [
          (
            etiqueta: 'Disponibles',
            prueba: (a, datos) =>
                estadoGuardado(a) == 'Disponible' && _usosDe(a, datos).isEmpty
          ),
          (
            etiqueta: 'Ocupados',
            prueba: (a, datos) =>
                estadoGuardado(a) == 'Disponible' && _usosDe(a, datos).isNotEmpty
          ),
          (
            etiqueta: 'Mantenimiento',
            prueba: (a, datos) => estadoGuardado(a) != 'Disponible'
          ),
        ],
        fields: [
          CrudField('Descripción', 'descripcion'),
          CrudField('Capacidad', 'capacidad',
              keyboardType: TextInputType.number),
          CrudField('Sede', 'sedeId',
              optionsEndpoint: '/ConsultarSedes', optionLabelKey: 'nombre'),
        ],
        itemTitle: (m) => '${m['descripcion']}',
        itemSubtitleWithOptions: (m, datos) {
          Map<String, dynamic>? sede;
          for (final item in datos['/ConsultarSedes'] ?? const []) {
            if ('${item['id']}' == '${m['sedeId']}') sede = item;
          }
          final usos = _usosDe(m, datos);
          final guardado = estadoGuardado(m);
          String estado;
          if (guardado == 'Mantenimiento') {
            estado = 'En mantenimiento';
          } else if (guardado == 'Inhabilitado') {
            estado = 'Inhabilitado';
          } else if (usos.isEmpty) {
            estado = 'Disponible';
          } else {
            estado =
                'Ocupado: ${usos.first['diasSemana'] ?? '-'} ${usos.first['horaInicio'] ?? ''}-${usos.first['horaFin'] ?? ''} con ${usos.first['instructor'] ?? 'instructor'}';
          }
          return 'Capacidad: ${m['capacidad'] ?? '-'} | Sede: ${sede?['nombre'] ?? 'Sin sede'}\n$estado';
        },
        detailBuilderWithData: _detalle,
        itemSubtitle: (_) => '',
        buildForm: (m) => {
          'descripcion_Ambiente': m['descripcion'] ?? '',
          'capacidad': m['capacidad'] ?? '',
          'Sede_id_sede': m['sedeId'] ?? '',
          'estado_Ambiente': m['estado'] ?? 'Disponible',
        },
        summaryBuilderWithData: _resumen,
      );

  static List<Map<String, dynamic>> _usosDe(
      Map<String, dynamic> ambiente, Map<String, List<Map<String, dynamic>>> datos) {
    return ((datos['/ConsultarProgramaciones'] ?? const []) as List)
        .whereType<Map<String, dynamic>>()
        .where((p) =>
            '${p['ambienteId'] ?? p['Ambientes_id_ambientes']}' ==
            '${ambiente['id']}')
        .toList();
  }

  /// Detalle al abrir un ambiente: ocupacion completa (quien, cuando,
  /// que actividad y en que ficha), no solo el resumen de la tarjeta.
  Widget _detalle(BuildContext context, Map<String, dynamic> ambiente,
      Map<String, List<Map<String, dynamic>>> datos) {
    Map<String, dynamic>? sede;
    for (final item in datos['/ConsultarSedes'] ?? const []) {
      if ('${item['id']}' == '${ambiente['sedeId']}') sede = item;
    }
    final usos = _usosDe(ambiente, datos);
    final guardado = estadoGuardado(ambiente);

    Widget fila(IconData icono, String etiqueta, String valor) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icono, size: 18, color: const Color(0xFF00435E)),
            const SizedBox(width: 10),
            Expanded(
              child: RichText(
                text: TextSpan(
                  style: DefaultTextStyle.of(context).style,
                  children: [
                    TextSpan(
                        text: '$etiqueta: ',
                        style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.w700, fontSize: 13)),
                    TextSpan(text: valor, style: GoogleFonts.dmSans(fontSize: 13)),
                  ],
                ),
              ),
            ),
          ]),
        );

    final String textoPildora;
    final Color colorFondo;
    final Color colorTexto;
    if (guardado == 'Mantenimiento') {
      textoPildora = 'En mantenimiento';
      colorFondo = Colors.grey.shade300;
      colorTexto = Colors.grey.shade800;
    } else if (guardado == 'Inhabilitado') {
      textoPildora = 'Inhabilitado';
      colorFondo = Colors.red.shade100;
      colorTexto = Colors.red.shade900;
    } else if (usos.isEmpty) {
      textoPildora = 'Disponible';
      colorFondo = const Color(0xFFE3F4DC);
      colorTexto = const Color(0xFF248200);
    } else {
      textoPildora = 'Ocupado (${usos.length})';
      colorFondo = Colors.orange.shade100;
      colorTexto = Colors.orange.shade900;
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(
          child: Text('${ambiente['descripcion']}',
              style: GoogleFonts.dmSans(
                  fontSize: 20, fontWeight: FontWeight.w800)),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: colorFondo,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            textoPildora,
            style: GoogleFonts.dmSans(
                fontSize: 12, fontWeight: FontWeight.w800, color: colorTexto),
          ),
        ),
      ]),
      if (esAdministrador(rol)) ...[
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: () => _alternarMantenimiento(context, ambiente),
          icon: Icon(guardado == 'Disponible'
              ? Icons.build_circle_outlined
              : Icons.check_circle_outline),
          label: Text(guardado == 'Disponible'
              ? 'Marcar en mantenimiento'
              : 'Marcar como disponible'),
        ),
      ],
      const SizedBox(height: 12),
      fila(Icons.groups_outlined, 'Capacidad', '${ambiente['capacidad'] ?? '-'} personas'),
      fila(Icons.place_outlined, 'Sede', '${sede?['nombre'] ?? 'Sin sede'}'),
      const Divider(),
      Text('Horario de uso',
          style: GoogleFonts.dmSans(fontSize: 14, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      if (usos.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text(
              'Este ambiente no tiene clases programadas: está libre.',
              style: GoogleFonts.dmSans(fontSize: 13, color: Colors.grey.shade700)),
        )
      else
        ...usos.map((p) => Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${p['actividad'] ?? 'Clase'} — Ficha ${p['ficha'] ?? p['fichaId'] ?? '-'}',
                        style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.w700, fontSize: 13.5)),
                    const SizedBox(height: 4),
                    Text(
                      '${p['diasSemana'] ?? '-'} · ${p['horaInicio'] ?? '?'} a ${p['horaFin'] ?? '?'}',
                      style: GoogleFonts.dmSans(fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Instructor: ${p['instructor'] ?? '-'}${(p['trimestre'] ?? '').toString().isNotEmpty ? ' · Trimestre: ${p['trimestre']}' : ''}${(p['estado'] ?? '').toString().isNotEmpty ? ' · ${p['estado']}' : ''}',
                      style: GoogleFonts.dmSans(
                          fontSize: 12, color: Colors.grey.shade700),
                    ),
                    if ((p['fechaInicio'] ?? '').toString().isNotEmpty ||
                        (p['fechaFin'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'Vigencia: ${p['fechaInicio'] ?? '?'} a ${p['fechaFin'] ?? '?'}',
                          style: GoogleFonts.dmSans(
                              fontSize: 11.5, color: Colors.grey.shade600),
                        ),
                      ),
                  ]),
            )),
    ]);
  }

  /// Admin pone o quita el ambiente de mantenimiento (POST al servlet).
  Future<void> _alternarMantenimiento(
      BuildContext context, Map<String, dynamic> ambiente) async {
    final aMantenimiento = estadoGuardado(ambiente) == 'Disponible';
    try {
      await ApiClient.instance.postForm('/ActualizarEstadoAmbiente', {
        'id': '${ambiente['id']}',
        'estado_Ambiente': aMantenimiento ? 'Mantenimiento' : 'Disponible',
      });
      if (context.mounted) Navigator.pop(context);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(aMantenimiento
              ? 'Ambiente marcado en mantenimiento. Desliza hacia abajo para actualizar.'
              : 'Ambiente disponible de nuevo. Desliza hacia abajo para actualizar.'),
        ));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.mensaje)));
      }
    }
  }

  Widget _resumen(BuildContext context, List<Map<String, dynamic>> ambientes,
      Map<String, List<Map<String, dynamic>>> datos) {
    final programaciones = datos['/ConsultarProgramaciones'] ?? const [];
    bool ocupado(a) => programaciones.any((p) =>
        '${p['ambienteId'] ?? p['Ambientes_id_ambientes']}' == '${a['id']}');
    final enMantenimiento =
        ambientes.where((a) => estadoGuardado(a) != 'Disponible').length;
    final libres =
        ambientes.where((a) => estadoGuardado(a) == 'Disponible' && !ocupado(a)).length;
    final ocupados =
        ambientes.where((a) => estadoGuardado(a) == 'Disponible' && ocupado(a)).length;
    Widget tarjeta(String valor, String etiqueta, IconData icono, Color color) =>
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Icon(icono, color: color),
            const SizedBox(width: 9),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(valor,
                    style: const TextStyle(
                        fontSize: 21, fontWeight: FontWeight.w800)),
                Text(etiqueta, style: const TextStyle(fontSize: 11)),
              ]),
            )
          ]),
        );
    return LayoutBuilder(builder: (context, limites) {
      final columnas = limites.maxWidth < 500 ? 1 : 2;
      return GridView.count(
        crossAxisCount: columnas,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: columnas == 1 ? 4 : 3,
        children: [
          tarjeta('${ambientes.length}', 'Total de ambientes',
              Icons.meeting_room, const Color(0xFF39A900)),
          tarjeta('$libres', 'Disponibles',
              Icons.check_circle_outline, const Color(0xFF248200)),
          tarjeta('$ocupados', 'Ocupados ahora',
              Icons.event_busy_outlined, Colors.orange.shade800),
          tarjeta('$enMantenimiento', 'En mantenimiento / inhabilitados',
              Icons.build_outlined, Colors.grey.shade700),
        ],
      );
    });
  }
}
