import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/usuario_sesion.dart';
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/notificaciones_service.dart';
import '../services/theme_controller.dart';
import '../services/role_permissions.dart';
import '../services/remote_data_service.dart';
import '../utils/horario.dart' as horario;
import '../widgets/sidebar.dart';

class HomeScreen extends StatefulWidget {
  final String rol;
  const HomeScreen({super.key, required this.rol});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _nombresMes = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre'
  ];
  static const _verde = Color(0xFF39A900);
  static const _verdeOscuro = Color(0xFF248200);

  List<Map<String, dynamic>> _programaciones = [];
  List<Map<String, dynamic>> _fichas = [];
  List<Map<String, dynamic>> _ambientes = [];
  UsuarioSesion? _sesion;
  String? _fichaAprendizId;
  String? _fichaAprendizCodigo;
  bool _loading = true;
  String? _error;
  String _iniciales = 'CC';
  DateTime _ahora = DateTime.now();
  Timer? _reloj;

  bool get _esRolInstructor => esInstructor(widget.rol);
  bool get _esRolAprendiz => esAprendiz(widget.rol);
  bool get _esRolAdmin => esAdministrador(widget.rol);
  bool get _esRolGestion => !_esRolInstructor && !_esRolAprendiz;

  @override
  void initState() {
    super.initState();
    _load();
    // El mensaje de inicio se recalcula cada 30 segundos para que la clase
    // "en curso" y la "próxima clase" se actualicen solas.
    _reloj = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() => _ahora = DateTime.now());
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final resultados = await Future.wait([
        RemoteDataService.instance.list('/ConsultarProgramaciones'),
        RemoteDataService.instance.list('/ConsultarFichas'),
        RemoteDataService.instance.list('/ConsultarAmbientes'),
        AuthService.instance.sesionActual(),
      ]);
      final sesion = resultados[3] as UsuarioSesion?;
      String? fichaId;
      String? fichaCodigo;
      if (_esRolAprendiz) {
        final fId = sesion?.fichaId;
        if (fId != null) {
          // El servidor ya conoce la ficha del aprendiz (tabla Ficha_Aprendiz).
          final fCod = sesion?.fichaCodigo;
          fichaId = '$fId';
          fichaCodigo = fCod == null ? null : '$fCod';
        } else {
          // Respaldo local mientras el backend no tenga asignada la ficha.
          final prefs = await SharedPreferences.getInstance();
          fichaId = prefs.getString('ficha_aprendiz_id');
          fichaCodigo = prefs.getString('ficha_aprendiz_codigo');
        }
      }
      final nombre = (sesion?.nombres ?? '').trim();
      final apellido = (sesion?.apellidos ?? '').trim();
      if (!mounted) return;
      setState(() {
        _programaciones = resultados[0] as List<Map<String, dynamic>>;
        _fichas = resultados[1] as List<Map<String, dynamic>>;
        _ambientes = resultados[2] as List<Map<String, dynamic>>;
        _sesion = sesion;
        _fichaAprendizId = fichaId;
        _fichaAprendizCodigo = fichaCodigo;
        _iniciales =
            '${nombre.isEmpty ? 'U' : nombre[0]}${apellido.isEmpty ? '' : apellido[0]}'
                .toUpperCase();
      });
      _programarRecordatorios();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudo cargar el inicio.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// Programa avisos "15 minutos antes" para cada clase de hoy del usuario.
  Future<void> _programarRecordatorios() async {
    if (_esRolGestion) return;
    final clases = _clasesDe(_ahora);
    final avisos = <({String titulo, String cuerpo, DateTime momento})>[];
    for (final c in clases) {
      final partes = '${c['horaInicio'] ?? ''}'.split(':');
      if (partes.length < 2) continue;
      final h = int.tryParse(partes[0]);
      final m = int.tryParse(partes[1]);
      if (h == null || m == null) continue;
      final aviso = DateTime(_ahora.year, _ahora.month, _ahora.day, h, m)
          .subtract(const Duration(minutes: 15));
      final quien = _esRolAprendiz
          ? 'Instructor ${c['instructor'] ?? '-'}'
          : 'Ficha ${c['ficha'] ?? '-'}';
      avisos.add((
        titulo: 'Clase a las ${_horaCorta(c['horaInicio'])}',
        cuerpo:
            '${c['actividad'] ?? 'Actividad'} • Ambiente ${c['ambiente'] ?? '-'} • $quien',
        momento: aviso,
      ));
    }
    if (avisos.isNotEmpty) {
      await NotificacionesService.programarRecordatorios(avisos);
    }
  }

  // ---------- Lógica de horario ----------

  /// Programaciones que le corresponden al usuario actual:
  /// instructor -> las suyas; aprendiz -> las de su ficha; gestión -> todas.
  List<Map<String, dynamic>> get _misProgramaciones {
    var datos = _programaciones;
    if (_esRolInstructor && _sesion != null) {
      datos = datos
          .where((p) =>
              '${p['instructorId'] ?? p['Usuarios_id_usuarios']}' ==
              '${_sesion!.idUsuario}')
          .toList();
    } else if (_esRolAprendiz && _fichaAprendizId != null) {
      datos = datos
          .where((p) =>
              '${p['fichaId'] ?? p['Ficha_id_ficha']}' == _fichaAprendizId)
          .toList();
    }
    return datos;
  }

  bool _coincideDia(Map<String, dynamic> p, DateTime fecha) =>
      horario.coincideDia('${p['diasSemana'] ?? ''}', fecha);

  bool _enVigencia(Map<String, dynamic> p, DateTime fecha) {
    final diaRef = DateTime(fecha.year, fecha.month, fecha.day);
    final ini = DateTime.tryParse('${p['fechaInicio'] ?? ''}');
    final fin = DateTime.tryParse('${p['fechaFin'] ?? ''}');
    if (ini != null &&
        diaRef.isBefore(DateTime(ini.year, ini.month, ini.day))) {
      return false;
    }
    if (fin != null && diaRef.isAfter(DateTime(fin.year, fin.month, fin.day))) {
      return false;
    }
    return true;
  }

  int? _minutos(dynamic valor) =>
      valor == null ? null : horario.minutosDe('$valor');

  String _horaCorta(dynamic valor) =>
      valor == null ? '' : horario.horaCorta('$valor');

  List<Map<String, dynamic>> _clasesDe(DateTime fecha) {
    final clases = _misProgramaciones
        .where((p) => _coincideDia(p, fecha) && _enVigencia(p, fecha))
        .toList();
    clases.sort((a, b) =>
        (_minutos(a['horaInicio']) ?? 0).compareTo(_minutos(b['horaInicio']) ?? 0));
    return clases;
  }

  Map<String, dynamic>? _claseEnCurso(List<Map<String, dynamic>> clases) {
    final ahoraMin = _ahora.hour * 60 + _ahora.minute;
    for (final c in clases) {
      final ini = _minutos(c['horaInicio']);
      final fin = _minutos(c['horaFin']);
      if (ini != null && fin != null && ahoraMin >= ini && ahoraMin <= fin) {
        return c;
      }
    }
    return null;
  }

  (Map<String, dynamic>, DateTime)? _proximaClase() {
    final ahoraMin = _ahora.hour * 60 + _ahora.minute;
    for (var offset = 0; offset < 8; offset++) {
      final fecha = DateTime(_ahora.year, _ahora.month, _ahora.day + offset);
      for (final c in _clasesDe(fecha)) {
        final ini = _minutos(c['horaInicio']) ?? 0;
        if (offset > 0 || ini > ahoraMin) return (c, fecha);
      }
    }
    return null;
  }

  String _etiquetaDia(DateTime fecha) {
    final hoy = DateTime(_ahora.year, _ahora.month, _ahora.day);
    final objetivo = DateTime(fecha.year, fecha.month, fecha.day);
    final offset = objetivo.difference(hoy).inDays;
    if (offset <= 0) return 'hoy';
    if (offset == 1) return 'mañana';
    return 'el ${horario.nombresDia[fecha.weekday - 1]}';
  }

  String get _fechaLarga =>
      '${horario.nombresDia[_ahora.weekday - 1]}, ${_ahora.day} de '
      '${_nombresMes[_ahora.month - 1]} de ${_ahora.year}';

  String get _saludo => horario.saludoSegunHora(_ahora);

  String get _primerNombre {
    final n = (_sesion?.nombres ?? '').trim();
    return n.isEmpty ? 'bienvenido' : n.split(' ').first;
  }

  String get _mensajeTitulo => '$_saludo, $_primerNombre';

  /// Detalles del mensaje según el rol y el momento del día.
  List<String> _detallesMensaje() {
    if (_esRolGestion) {
      final clasesHoy = _clasesDe(_ahora);
      final ocupados = _ambientesEnUso(clasesHoy);
      return [
        clasesHoy.isEmpty
            ? 'Hoy no hay clases programadas.'
            : 'Hoy hay ${clasesHoy.length} clase(s) programada(s).',
        ocupados.isEmpty
            ? 'En este momento ningún ambiente está en uso.'
            : 'En este momento hay ${ocupados.length} ambiente(s) en uso.',
        'La institución cuenta con ${_ambientes.length} ambientes registrados.',
      ];
    }

    if (_esRolAprendiz && _fichaAprendizId == null) {
      return [
        'Elige tu ficha para mostrarte tus clases,',
        'el instructor que te corresponde y el ambiente donde te toca.',
      ];
    }

    final clasesHoy = _clasesDe(_ahora);
    final enCurso = _claseEnCurso(clasesHoy);
    if (enCurso != null) {
      final hasta = _horaCorta(enCurso['horaFin']);
      if (_esRolInstructor) {
        return [
          'Tienes clase ahora mismo en el ambiente ${enCurso['ambiente'] ?? '-'}.',
          'Estás con la ficha ${enCurso['ficha'] ?? '-'} (${enCurso['actividad'] ?? 'actividad'}).',
          'La sesión termina a las $hasta.',
        ];
      }
      return [
        'Ahora mismo estás en clase con el instructor ${enCurso['instructor'] ?? '-'}.',
        'El ambiente asignado es ${enCurso['ambiente'] ?? '-'}.',
        'La sesión termina a las $hasta.',
      ];
    }

    final proxima = _proximaClase();
    if (proxima == null) {
      return [
        'No tienes clases próximas en tu horario.',
        'Aprovecha para descansar o repasar.',
      ];
    }
    final clase = proxima.$1;
    final fecha = proxima.$2;
    final cuando = _etiquetaDia(fecha);
    final rango =
        '${_horaCorta(clase['horaInicio'])} a ${_horaCorta(clase['horaFin'])}';
    if (_esRolInstructor) {
      return [
        'Tu próxima clase es $cuando:',
        '${clase['actividad'] ?? 'Actividad'} con la ficha ${clase['ficha'] ?? '-'} en el ambiente ${clase['ambiente'] ?? '-'}.',
        'Horario: $rango.',
      ];
    }
    return [
      'Tu próxima clase es $cuando:',
      '${clase['actividad'] ?? 'Actividad'} con el instructor ${clase['instructor'] ?? '-'}.',
      'Ambiente ${clase['ambiente'] ?? '-'}, horario: $rango.',
    ];
  }

  Set<String> _ambientesEnUso(List<Map<String, dynamic>> clasesHoy) {
    final ahoraMin = _ahora.hour * 60 + _ahora.minute;
    final ocupados = <String>{};
    for (final c in clasesHoy) {
      final ini = _minutos(c['horaInicio']);
      final fin = _minutos(c['horaFin']);
      if (ini != null && fin != null && ahoraMin >= ini && ahoraMin <= fin) {
        ocupados.add('${c['ambienteId'] ?? c['ambiente']}');
      }
    }
    return ocupados;
  }

  // ---------- Interfaz ----------

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final compacto = MediaQuery.sizeOf(context).width < 850;
    final surface = dark ? const Color(0xFF17272F) : Colors.white;
    final background = dark ? const Color(0xFF101B21) : const Color(0xFFF4F7F8);
    return Scaffold(
      backgroundColor: background,
      body: SafeArea(
        child: Row(children: [
          Sidebar(rol: widget.rol, paginaActual: 'home'),
          Expanded(
            child: Column(children: [
              Container(
                  height: 64,
                  padding: EdgeInsets.symmetric(horizontal: compacto ? 12 : 26),
                  color: surface,
                  child: Row(children: [
                    Text(compacto ? 'Inicio' : 'Dashboard Principal',
                        style: GoogleFonts.dmSans(
                            fontSize: compacto ? 20 : 24,
                            fontWeight: FontWeight.w800,
                            color:
                                dark ? Colors.white : const Color(0xFF003D5A))),
                    const Spacer(),
                    IconButton(
                        tooltip: 'Cambiar modo oscuro',
                        onPressed: ThemeController.instance.toggle,
                        icon: Icon(
                            dark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            color: dark
                                ? Colors.white70
                                : const Color(0xFF35526A))),
                    const SizedBox(width: 8),
                    Tooltip(
                        message: 'Mi Perfil',
                        child: InkWell(
                            borderRadius: BorderRadius.circular(30),
                            onTap: () => Navigator.pushNamed(context, '/perfil',
                                arguments: widget.rol),
                            child: CircleAvatar(
                                radius: 18,
                                backgroundColor: const Color(0xFFE6F5DF),
                                child: Text(_iniciales,
                                    style: GoogleFonts.dmSans(
                                        color: const Color(0xFF248200),
                                        fontWeight: FontWeight.w700))))),
                  ])),
              ValueListenableBuilder<bool>(
                valueListenable: RemoteDataService.instance.usandoCache,
                builder: (context, enCache, _) => enCache
                    ? Material(
                        color: const Color(0xFFB45309),
                        child: SafeArea(
                          top: false,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 6),
                            child: Row(children: [
                              const Icon(Icons.cloud_off_outlined,
                                  size: 15, color: Colors.white),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(
                                      'Sin conexión: mostrando datos guardados.',
                                      style: GoogleFonts.dmSans(
                                          fontSize: 12,
                                          color: Colors.white))),
                            ]),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
              Expanded(
                child: RefreshIndicator(onRefresh: _load, child: _contenido()),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _contenido() {
    if (_loading) {
      return const Center(
          child: Padding(
              padding: EdgeInsets.all(56), child: CircularProgressIndicator()));
    }
    if (_error != null) return _errorCard();

    return LayoutBuilder(builder: (context, limites) {
      final ancho = limites.maxWidth;
      final compacto = ancho < 640;
      final horizontal = ancho >= 1000;
      final dark = Theme.of(context).brightness == Brightness.dark;

      final izquierda = <Widget>[
        if (_esRolAdmin)
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
                onPressed: _showCreateMenu,
                icon: const Icon(Icons.add_circle_outline, size: 18),
                label: Text('Crear registro',
                    style:
                        GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _verde,
                    foregroundColor: Colors.white,
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 19, vertical: 14))),
          ),
        _tarjetaSaludo(_mensajeTitulo, _detallesMensaje(), compacto: compacto),
        _selectorFicha(),
        if (_esRolGestion) ...[
          const SizedBox(height: 16),
          _indicadoresGestion(),
        ],
      ];

      final derecha = <Widget>[
        SizedBox(height: horizontal ? 0 : 18),
        _seccionHorario(compacto, dark),
      ];

      return SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.all(compacto ? 16 : 26),
        child: horizontal
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                      flex: 5,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: izquierda)),
                  const SizedBox(width: 22),
                  Expanded(
                      flex: 6,
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: derecha)),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [...izquierda, ...derecha]),
      );
    });
  }

  Widget _tarjetaSaludo(String titulo, List<String> detalles,
      {required bool compacto}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(top: 16),
      padding: EdgeInsets.all(compacto ? 20 : 28),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_verde, _verdeOscuro],
        ),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(_fechaLarga.toUpperCase(),
            style: GoogleFonts.dmSans(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: Colors.white70)),
        const SizedBox(height: 8),
        Text(titulo,
            style: GoogleFonts.dmSans(
                fontSize: compacto ? 22 : 28,
                fontWeight: FontWeight.w800,
                color: Colors.white)),
        const SizedBox(height: 14),
        for (final d in detalles)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                  margin: const EdgeInsets.only(top: 7),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                      color: Colors.white70, borderRadius: BorderRadius.circular(3))),
              const SizedBox(width: 9),
              Expanded(
                  child: Text(d,
                      style: GoogleFonts.dmSans(
                          fontSize: compacto ? 13 : 15,
                          height: 1.35,
                          color: Colors.white))),
            ]),
          ),
      ]),
    );
  }

  Widget _selectorFicha() {
    if (!_esRolAprendiz) return const SizedBox.shrink();
    final tieneFicha = _fichaAprendizId != null;
    return Card(
      margin: const EdgeInsets.only(top: 14),
      child: ListTile(
        leading: Icon(Icons.badge_outlined,
            color: tieneFicha ? _verdeOscuro : Colors.orange.shade800),
        title: Text(tieneFicha ? 'Mi ficha: $_fichaAprendizCodigo' : 'Elige tu ficha',
            style: GoogleFonts.dmSans(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(
            tieneFicha
                ? 'Toca para cambiarla si es necesario.'
                : 'Necesaria para mostrarte solo tus clases.',
            style: GoogleFonts.dmSans(fontSize: 12)),
        trailing: const Icon(Icons.chevron_right),
        onTap: _elegirFicha,
      ),
    );
  }

  Future<void> _elegirFicha() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(18, 0, 18, 22), children: [
          Text('Elige tu ficha',
              style: GoogleFonts.dmSans(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Verás únicamente la programación de esa ficha.',
              style: GoogleFonts.dmSans(color: Colors.grey, fontSize: 13)),
          const SizedBox(height: 8),
          for (final f in _fichas)
            ListTile(
              leading: Icon(
                  '${f['id']}' == _fichaAprendizId
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: _verde),
              title: Text('Ficha ${f['codigo'] ?? f['id']}',
                  style: GoogleFonts.dmSans(fontWeight: FontWeight.w600)),
              subtitle: Text('Vigencia: ${_rangoFicha(f)}',
                  style: GoogleFonts.dmSans(fontSize: 12)),
              onTap: () async {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('ficha_aprendiz_id', '${f['id']}');
                await prefs.setString(
                    'ficha_aprendiz_codigo', '${f['codigo'] ?? f['id']}');
                // Se intenta guardar también en el servidor (Ficha_Aprendiz).
                try {
                  await ApiClient.instance
                      .postForm('/AsignarFichaAprendiz', {'idFicha': '${f['id']}'});
                } catch (_) {
                  // Sin conexión o backend sin la tabla: queda el respaldo local.
                }
                if (sheetContext.mounted) Navigator.pop(sheetContext);
                _load();
              },
            ),
          if (_fichas.isEmpty)
            const Padding(
                padding: EdgeInsets.all(18),
                child: Text('No hay fichas registradas todavía.')),
        ]),
      ),
    );
  }

  String _rangoFicha(Map<String, dynamic> f) {
    final ini = '${f['fechaInicio'] ?? ''}';
    final fin = '${f['fechaFin'] ?? ''}';
    if (ini.isEmpty || ini == 'null') return fin;
    if (fin.isEmpty || fin == 'null') return ini;
    return '$ini → $fin';
  }

  Widget _seccionHorario(bool compacto, bool dark) {
    final clases = _clasesDe(_ahora);
    final enCurso = _claseEnCurso(clases);
    final tituloColor = dark ? Colors.white : const Color(0xFF003D5A);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text(_esRolGestion ? 'Clases de hoy' : 'Mi horario de hoy',
            style: GoogleFonts.dmSans(
                fontSize: 17, fontWeight: FontWeight.w800, color: tituloColor)),
        const Spacer(),
        TextButton.icon(
            onPressed: () => Navigator.pushNamed(context, '/programacion',
                arguments: widget.rol),
            icon: const Icon(Icons.calendar_month, size: 16),
            label: const Text('Ver todo')),
      ]),
      const SizedBox(height: 4),
      if (clases.isEmpty)
        Container(
            width: double.infinity,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
                color: dark ? const Color(0xFF17272F) : Colors.white,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                    color:
                        dark ? const Color(0xFF29414C) : const Color(0xFFE0E7EB))),
            child: Column(children: [
              const Icon(Icons.event_available_outlined,
                  size: 34, color: Color(0xFF6B7A89)),
              const SizedBox(height: 8),
              Text('No hay clases para hoy.',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.dmSans(
                      fontSize: 13, color: const Color(0xFF52606D))),
            ]))
      else
        for (final c in clases)
          _tarjetaClase(c, enCurso != null && '${c['id']}' == '${enCurso['id']}'),
    ]);
  }

  Widget _tarjetaClase(Map<String, dynamic> p, bool enCurso) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final quien = _esRolAprendiz
        ? 'Instructor: ${p['instructor'] ?? '-'}'
        : 'Ficha: ${p['ficha'] ?? '-'}'
            '${_esRolGestion ? ' • Instructor: ${p['instructor'] ?? '-'}' : ''}';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF17272F) : Colors.white,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
            color: enCurso
                ? _verde
                : dark
                    ? const Color(0xFF29414C)
                    : const Color(0xFFE0E7EB),
            width: enCurso ? 1.6 : 1),
      ),
      child: Row(children: [
        CircleAvatar(
          backgroundColor: enCurso
              ? _verde.withValues(alpha: .15)
              : dark
                  ? const Color(0xFF29414C)
                  : const Color(0xFFEAF7E4),
          child: Icon(enCurso ? Icons.play_arrow_rounded : Icons.book_outlined,
              color: enCurso ? _verdeOscuro : const Color(0xFF35526A), size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p['actividad'] ?? 'Actividad'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                        fontWeight: FontWeight.w700, fontSize: 14)),
                const SizedBox(height: 3),
                Text('$quien\nAmbiente: ${p['ambiente'] ?? '-'}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.dmSans(
                        fontSize: 12,
                        height: 1.35,
                        color:
                            dark ? Colors.white60 : const Color(0xFF52606D))),
              ]),
        ),
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
                color: enCurso ? _verde : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border: enCurso
                    ? null
                    : Border.all(color: const Color(0xFFDDE5EA))),
            child: Text(
                enCurso ? 'EN CURSO' : _horaCorta(p['horaInicio']),
                style: GoogleFonts.dmSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: enCurso ? Colors.white : const Color(0xFF35526A))),
          ),
          const SizedBox(height: 4),
          Text('hasta ${_horaCorta(p['horaFin'])}',
              style: GoogleFonts.dmSans(
                  fontSize: 11,
                  color: dark ? Colors.white38 : const Color(0xFF718096))),
        ]),
      ]),
    );
  }

  Widget _indicadoresGestion() {
    final clasesHoy = _clasesDe(_ahora);
    final ocupados = _ambientesEnUso(clasesHoy);
    final disponibles =
        _ambientes.length > ocupados.length ? _ambientes.length - ocupados.length : 0;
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
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(valor,
                        style: GoogleFonts.dmSans(
                            fontSize: 21, fontWeight: FontWeight.w800)),
                    Text(etiqueta, style: GoogleFonts.dmSans(fontSize: 11)),
                  ]),
            ),
          ]),
        );
    return LayoutBuilder(builder: (context, limites) {
      final columnas = limites.maxWidth < 520 ? 1 : 3;
      return GridView.count(
        crossAxisCount: columnas,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: columnas == 1 ? 4 : 2.2,
        children: [
          tarjeta('${clasesHoy.length}', 'Clases hoy', Icons.today_outlined,
              const Color(0xFF39A900)),
          tarjeta('${ocupados.length}', 'Ambientes en uso',
              Icons.meeting_room_outlined, Colors.orange.shade800),
          tarjeta('$disponibles', 'Ambientes libres',
              Icons.check_circle_outline, const Color(0xFF248200)),
        ],
      );
    });
  }

  Widget _errorCard() => Card(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined,
                size: 42, color: Color(0xFF6B7A89)),
            const SizedBox(height: 12),
            Text(_error!, style: GoogleFonts.dmSans(color: const Color(0xFF52606D))),
            const SizedBox(height: 14),
            OutlinedButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'))
          ]))));

  Future<void> _showCreateMenu() async {
    final pages =
        <({String title, String detail, IconData icon, String route})>[
      (
        title: 'Nueva ficha',
        detail: 'Crear una ficha de formación.',
        icon: Icons.description_outlined,
        route: '/fichas'
      ),
      (
        title: 'Nuevo programa',
        detail: 'Crear un programa de formación.',
        icon: Icons.school_outlined,
        route: '/programas'
      ),
      (
        title: 'Nuevo ambiente',
        detail: 'Registrar un ambiente.',
        icon: Icons.meeting_room_outlined,
        route: '/ambientes'
      ),
      (
        title: 'Nueva actividad',
        detail: 'Registrar actividad de aprendizaje.',
        icon: Icons.assignment_turned_in_outlined,
        route: '/actividades'
      ),
      (
        title: 'Nuevo usuario',
        detail: 'Crear usuario en el sistema.',
        icon: Icons.person_add_alt_1_outlined,
        route: '/registrar_usuario'
      ),
    ];
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
          child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * .72),
            child: SingleChildScrollView(
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('Crear registro',
                      style: GoogleFonts.dmSans(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text('Elige el tipo de registro que deseas crear.',
                      style: GoogleFonts.dmSans(color: Colors.grey)),
                  const SizedBox(height: 12),
                  for (final page in pages)
                    ListTile(
                      leading: CircleAvatar(
                          backgroundColor: const Color(0xFFE6F5DF),
                          child:
                              Icon(page.icon, color: const Color(0xFF248200))),
                      title: Text(page.title,
                          style:
                              GoogleFonts.dmSans(fontWeight: FontWeight.w700)),
                      subtitle: Text(page.detail,
                          style: GoogleFonts.dmSans(fontSize: 12)),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        Navigator.pushNamed(context, page.route,
                            arguments: widget.rol);
                      },
                    ),
                ]))),
      )),
    );
  }
}
