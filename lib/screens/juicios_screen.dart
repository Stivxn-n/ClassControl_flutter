import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_client.dart';
import '../services/remote_data_service.dart';
import '../services/auth_service.dart';
import '../services/role_permissions.dart';
import '../widgets/page_header.dart';
import '../widgets/sidebar.dart';

/// Juicios evaluativos: el aprendiz consulta los suyos; instructor,
/// coordinador y administrador los registran por aprendiz.
class JuiciosScreen extends StatefulWidget {
  final String rol;
  const JuiciosScreen({super.key, required this.rol});

  @override
  State<JuiciosScreen> createState() => _JuiciosScreenState();
}

class _JuiciosScreenState extends State<JuiciosScreen> {
  List<Map<String, dynamic>> _juicios = [];
  List<Map<String, dynamic>> _aprendices = [];
  List<Map<String, dynamic>> _resultados = [];
  List<Map<String, dynamic>> _trimestres = [];
  bool _loading = true;
  String? _error;

  bool get _esAprendizRol => esAprendiz(widget.rol);
  bool get _puedeGestionar =>
      esAdministrador(widget.rol) ||
      esInstructor(widget.rol) ||
      widget.rol.trim().toLowerCase() == 'coordinador';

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
    try {
      final peticiones = <Future<dynamic>>[
        RemoteDataService.instance.list('/ConsultarJuicios'),
        if (_puedeGestionar)
          RemoteDataService.instance.list('/ConsultarUsuarios'),
        if (_puedeGestionar) ...[
          RemoteDataService.instance.list('/ConsultarResultados'),
          RemoteDataService.instance.list('/ConsultarTrimestres'),
        ],
        if (!_esAprendizRol) AuthService.instance.sesionActual(),
      ];
      final resultados = await Future.wait(peticiones);
      if (!mounted) return;

      int idx = 0;
      setState(() {
        _juicios = resultados[idx++] as List<Map<String, dynamic>>;
        if (_puedeGestionar) {
          _aprendices = (resultados[idx++] as List<Map<String, dynamic>>)
              .where((u) => u['rolId'] == 2 || '${u['rol'] ?? ''}' == '2')
              .toList();
          _resultados = resultados[idx++] as List<Map<String, dynamic>>;
          _trimestres = resultados[idx++] as List<Map<String, dynamic>>;
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'No se pudieron cargar los juicios evaluativos.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 760;
    return Scaffold(
      body: Row(children: [
        Sidebar(rol: widget.rol, paginaActual: 'juicios'),
        Expanded(child: Column(children: [
          Padding(
              padding: EdgeInsets.fromLTRB(
                  compacto ? 16 : 32, compacto ? 16 : 28, compacto ? 16 : 32, 0),
              child: PageHeader(
                title: 'Juicios evaluativos',
                subtitle: _esAprendizRol
                    ? 'Tu avance evaluativo en la formación.'
                    : 'Consulta y registra los juicios de cada aprendiz.',
                action: _puedeGestionar
                    ? ElevatedButton.icon(
                        onPressed: () => _formJuicio(),
                        icon: const Icon(Icons.add, color: Colors.white),
                        label: const Text('Nuevo juicio',
                            style: TextStyle(color: Colors.white)),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF39A900)),
                      )
                    : null,
              )),
          Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _mensaje(_error!, reintentar: true)
                      : _juicios.isEmpty
                          ? _mensaje(_esAprendizRol
                              ? 'Todavía no tienes juicios evaluativos registrados.'
                              : 'No hay juicios evaluativos registrados.')
                          : RefreshIndicator(
                              onRefresh: () => _load(),
                              child: ListView.separated(
                                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                itemCount: _juicios.length,
                                separatorBuilder: (_, __) => const SizedBox(height: 8),
                                itemBuilder: (_, i) => _tarjeta(_juicios[i]),
                              ),
                            )),
        ])),
      ]),
    );
  }

  Widget _tarjeta(Map<String, dynamic> j) {
    final valoracion = '${j['valoracion']}';
    final aprobado = valoracion.toLowerCase().contains('aprob');
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${j['resultado'] ?? 'Resultado sin asignar'}',
                  style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.w800, fontSize: 14.5)),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: aprobado
                    ? const Color(0xFFE3F4DC)
                    : valoracion.toLowerCase().contains('proceso')
                        ? Colors.orange.shade100
                        : Colors.blueGrey.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(valoracion,
                  style: GoogleFonts.dmSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: aprobado
                          ? const Color(0xFF248200)
                          : valoracion.toLowerCase().contains('proceso')
                              ? Colors.orange.shade900
                              : Colors.blueGrey.shade700)),
            ),
            if (_puedeGestionar) ...[
              IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined,
                      color: Color(0xFF39A900), size: 20),
                  onPressed: () => _formJuicio(j: j)),
            ],
            if (_esAdmin()) ...[
              const SizedBox(width: 4),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  icon:
                      const Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  onPressed: () => _eliminar(j)),
            ],
          ]),
          const SizedBox(height: 6),
          Wrap(spacing: 14, runSpacing: 4, children: [
            if (!_esAprendizRol && (j['aprendiz'] ?? '').toString().isNotEmpty)
              _dato(Icons.person_outline, '${j['aprendiz']}'),
            if ((j['trimestre'] ?? '').toString().isNotEmpty)
              _dato(Icons.timeline, '${j['trimestre']}'),
            if ((j['fechaRegistro'] ?? '').toString().isNotEmpty)
              _dato(Icons.schedule,
                  '${j['fechaRegistro'].toString().substring(0, 16)}'),
          ]),
          if ((j['observacion'] ?? '').toString().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('${j['observacion']}',
                style: GoogleFonts.dmSans(
                    fontSize: 12.5, color: Colors.grey.shade700)),
          ],
        ]),
      ),
    );
  }

  bool _esAdmin() => esAdministrador(widget.rol);

  Widget _dato(IconData icono, String texto) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 4),
          Text(texto,
              style: GoogleFonts.dmSans(
                  fontSize: 12, color: Colors.grey.shade700)),
        ],
      );

  Future<void> _formJuicio({Map<String, dynamic>? j}) async {
    final editando = j != null;
    final obsCtrl = TextEditingController(text: '${j?['observacion'] ?? ''}');
    int? aprendizId = j?['aprendizId'] as int?;
    int? resultadoId = j?['resultadoId'] as int?;
    int? trimestreId = j?['trimestreId'] as int?;
    String valoracion =
        editando ? '${j['valoracion']}' : 'Aprobado';

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(editando
              ? 'Editar juicio evaluativo'
              : 'Nuevo juicio evaluativo'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<int>(
                value: aprendizId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Aprendiz *'),
                items: _aprendices
                    .map((a) => DropdownMenuItem(
                        value: a['id'] as int?,
                        child: Text('${a['nombres'] ?? ''} ${a['apellidos'] ?? ''}'
                            .trim())))
                    .toList(),
                onChanged: editando
                    ? null
                    : (v) => setDialogState(() => aprendizId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: valoracion,
                decoration: const InputDecoration(labelText: 'Valoración *'),
                items: const ['Aprobado', 'En proceso', 'Por evaluar']
                    .map((v) => DropdownMenuItem(value: v, child: Text(v)))
                    .toList(),
                onChanged: (v) => setDialogState(() => valoracion = v ?? 'Aprobado'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: resultadoId,
                isExpanded: true,
                decoration:
                    const InputDecoration(labelText: 'Resultado de aprendizaje'),
                items: _resultados
                    .map((r) => DropdownMenuItem(
                        value: r['id'] as int?,
                        child: Text('${r['descripcion'] ?? r['id']}',
                            overflow: TextOverflow.ellipsis)))
                    .toList(),
                onChanged: (v) => setDialogState(() => resultadoId = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: trimestreId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Trimestre'),
                items: _trimestres
                    .map((t) => DropdownMenuItem(
                        value: t['id'] as int?,
                        child:
                            Text('Trimestre ${t['numTrimestre'] ?? t['id']}')))
                    .toList(),
                onChanged: (v) => setDialogState(() => trimestreId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: obsCtrl,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Observación'),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar')),
            FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF39A900)),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Guardar')),
          ],
        ),
      ),
    );

    obsCtrl.dispose();
    if (ok != true || !mounted) return;
    try {
      if (editando) {
        await ApiClient.instance.postForm('/ActualizarJuicio', {
          'id': '${j['id']}',
          'valoracion': valoracion,
          if (resultadoId != null) 'resultadoId': '$resultadoId',
          if (trimestreId != null) 'trimestreId': '$trimestreId',
          'observacion': obsCtrl.text,
        });
      } else {
        await ApiClient.instance.postForm('/GuardarJuicio', {
          'idAprendiz': '$aprendizId',
          'valoracion': valoracion,
          if (resultadoId != null) 'resultadoId': '$resultadoId',
          if (trimestreId != null) 'trimestreId': '$trimestreId',
          'observacion': obsCtrl.text,
        });
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(editando
                ? '\u2705 Juicio actualizado'
                : '\u2705 Juicio guardado')));
        _load();
      }
    } on ApiException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _eliminar(Map<String, dynamic> j) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar juicio'),
        content: const Text('¿Eliminar este juicio evaluativo? No se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child:
                  const Text('Eliminar', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ApiClient.instance.postForm('/EliminarJuicio', {'id': '${j['id']}'});
      _load();
    } on ApiException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Widget _mensaje(String texto, {bool reintentar = false}) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(reintentar ? Icons.wifi_off : Icons.inbox_outlined,
                size: 44, color: Colors.grey),
            const SizedBox(height: 12),
            Text(texto, textAlign: TextAlign.center),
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
