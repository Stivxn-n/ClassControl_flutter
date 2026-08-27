import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/api_client.dart';
import '../services/remote_data_service.dart';
import '../services/auth_service.dart';
import '../services/role_permissions.dart';
import '../widgets/page_header.dart';
import '../widgets/sidebar.dart';
import '../widgets/remote_crud_screen.dart';

class ActividadesScreen extends StatelessWidget {
  final String rol;
  const ActividadesScreen({super.key, required this.rol});

  @override
  Widget build(BuildContext context) {
    // El aprendiz solo ve las actividades que aparecen en su propia
    // ficha; el resto de roles conserva la gestion completa.
    if (esAprendiz(rol)) return const _ActividadesAprendizScreen();
    return RemoteCrudScreen(
      rol: rol,
      paginaActual: 'actividades',
      title: 'Gestión de Actividades',
      subtitle: 'Administra las actividades de aprendizaje.',
      listEndpoint: '/ConsultarActividades',
      createEndpoint: '/RegistrarActividad',
      updateEndpoint: '/ActualizarActividad',
      deleteEndpoint: '/EliminarActividad',
      fields: [
        CrudField('Código', 'codigoActividad',
            keyboardType: TextInputType.number),
        CrudField('Nombre', 'nombre'),
        CrudField('Descripción', 'descripcion', requiredField: false),
        CrudField('Resultado de aprendizaje', 'resultadoId',
            optionsEndpoint: '/ConsultarResultados',
            optionLabelKey: 'descripcion'),
      ],
      itemTitle: (m) => '${m['codigoActividad']} — ${m['nombre']}',
      itemSubtitleWithOptions: (m, datos) {
        final resultado = (datos['/ConsultarResultados'] ?? const [])
            .where((x) => '${x['id']}' == '${m['resultadoId']}');
        final nombre = resultado.isEmpty
            ? 'Sin resultado asignado'
            : '${resultado.first['descripcion'] ?? resultado.first['nombre'] ?? 'Resultado'}';
        return '${m['descripcion'] ?? ''} | Resultado: $nombre';
      },
      itemSubtitle: (_) => '',
      buildForm: (m) => {
        'codigo_Actividad': m['codigoActividad'] ?? '',
        'nombre_Act': m['nombre'] ?? '',
        'descripcion': m['descripcion'] ?? '',
        'Resultado_aprendizaje_id_resultado_aprendizaje':
            m['resultadoId'] ?? '',
      },
    );
  }
}

// ════════════════════════════════════════════════════════════════
//  Vista del APRENDIZ: solo actividades ligadas a su ficha.
// ════════════════════════════════════════════════════════════════
class _ActividadesAprendizScreen extends StatefulWidget {
  const _ActividadesAprendizScreen();

  @override
  State<_ActividadesAprendizScreen> createState() =>
      _ActividadesAprendizScreenState();
}

class _ActividadesAprendizScreenState
    extends State<_ActividadesAprendizScreen> {
  List<Map<String, dynamic>> _actividades = [];
  List<Map<String, dynamic>> _programaciones = [];
  bool _loading = true;
  String? _error;
  String? _fichaId;
  String? _fichaCodigo;

  List<Map<String, dynamic>> get _misActividades {
    if (_fichaId == null) return const [];
    final idsUsados = _programaciones
        .where((p) => '${p['fichaId'] ?? p['Ficha_id_ficha']}' == _fichaId)
        .map((p) => '${p['actividadId'] ?? p['Actividades_id_actividades']}')
        .toSet();
    return _actividades
        .where((a) => idsUsados.contains('${a['id']}'))
        .toList();
  }

  List<Map<String, dynamic>> _clasesDe(String idActividad) =>
      _programaciones
          .where((p) =>
              '${p['fichaId'] ?? p['Ficha_id_ficha']}' == _fichaId &&
              '${p['actividadId'] ?? p['Actividades_id_actividades']}' ==
                  idActividad)
          .toList();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final prefs = await SharedPreferences.getInstance();
    _fichaId = prefs.getString('ficha_aprendiz_id');
    _fichaCodigo = prefs.getString('ficha_aprendiz_codigo');
    try {
      final resultados = await Future.wait([
        RemoteDataService.instance.list('/ConsultarProgramaciones'),
        RemoteDataService.instance.list('/ConsultarActividades'),
        AuthService.instance.sesionActual(),
      ]);
      if (!mounted) return;
      final sesion = resultados[2] as dynamic;
      final fId = sesion?.fichaId as int?;
      if (fId != null) {
        final fCod = sesion?.fichaCodigo as int?;
        setState(() {
          _fichaId = '$fId';
          _fichaCodigo = fCod == null ? null : '$fCod';
        });
      }
      setState(() {
        _programaciones = resultados[0] as List<Map<String, dynamic>>;
        _actividades = resultados[1] as List<Map<String, dynamic>>;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'No se pudieron cargar las actividades.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 760;
    return Scaffold(
      body: Row(children: [
        Sidebar(rol: 'aprendiz', paginaActual: 'actividades'),
        Expanded(child: Column(children: [
          Padding(
              padding: EdgeInsets.fromLTRB(
                  compacto ? 16 : 32, compacto ? 16 : 28, compacto ? 16 : 32, 0),
              child: PageHeader(
                title: (_fichaCodigo ?? '').isNotEmpty
                    ? 'Mis actividades · Ficha $_fichaCodigo'
                    : 'Mis actividades',
                subtitle: _fichaId == null
                    ? 'Elige tu ficha para ver tus actividades.'
                    : 'Actividades de tu formación SENA.',
              )),
          Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _mensaje(_error!, reintentar: true)
                      : _cuerpo()),
        ])),
      ]),
    );
  }

  Widget _cuerpo() {
    if (_fichaId == null) {
      return _mensaje(
        'Elige primero tu ficha en Inicio; ahí verás únicamente tus clases y actividades.',
        accion: FilledButton.icon(
          onPressed: () =>
              Navigator.pushReplacementNamed(context, '/home',
                  arguments: 'aprendiz'),
          icon: const Icon(Icons.home_outlined),
          label: const Text('Ir a Inicio'),
        ),
      );
    }
    final lista = _misActividades;
    if (lista.isEmpty) {
      return _mensaje('Tu ficha todavía no tiene actividades asignadas.');
    }
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: lista.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, i) {
          final a = lista[i];
          final clases = _clasesDe('${a['id']}');
          return Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${a['codigoActividad']} — ${a['nombre']}',
                        style: GoogleFonts.dmSans(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    if ((a['descripcion'] ?? '').toString().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text('${a['descripcion']}',
                            style: GoogleFonts.dmSans(
                                fontSize: 12.5, color: Colors.grey.shade700)),
                      ),
                    if (clases.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      ...clases.map((p) => Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Row(children: [
                              const Icon(Icons.schedule,
                                  size: 15, color: Color(0xFF39A900)),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${p['diasSemana'] ?? ''} ${p['horaInicio'] ?? ''}-${p['horaFin'] ?? ''} · ${p['ambiente'] ?? 'Sin ambiente'} · ${p['instructor'] ?? ''}',
                                  style: GoogleFonts.dmSans(fontSize: 12.5),
                                ),
                              ),
                            ]),
                          )),
                    ],
                  ]),
            ),
          );
        },
      ),
    );
  }

  Widget _mensaje(String texto, {Widget? accion, bool reintentar = false}) =>
      Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(reintentar ? Icons.wifi_off : Icons.inbox_outlined,
                size: 44, color: Colors.grey),
            const SizedBox(height: 12),
            Text(texto, textAlign: TextAlign.center),
            if (accion != null) ...[const SizedBox(height: 14), accion],
            if (reintentar) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar')),
            ],
          ]),
        ),
      );
}
