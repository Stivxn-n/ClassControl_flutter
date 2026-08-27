import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_client.dart';
import '../services/remote_data_service.dart';
import '../services/role_permissions.dart';
import '../widgets/page_header.dart';
import '../widgets/sidebar.dart';

/// Reportes de incidencias: el instructor reporta (p.ej. un ambiente
/// ocupado o dañado) y el administrador lo atiende con una respuesta.
class IncidenciasScreen extends StatefulWidget {
  final String rol;
  const IncidenciasScreen({super.key, required this.rol});

  @override
  State<IncidenciasScreen> createState() => _IncidenciasScreenState();
}

class _IncidenciasScreenState extends State<IncidenciasScreen> {
  List<Map<String, dynamic>> _reportes = [];
  List<Map<String, dynamic>> _ambientes = [];
  bool _loading = true;
  String? _error;

  bool get _esAdmin => esAdministrador(widget.rol);
  bool get _puedeReportar => esInstructor(widget.rol);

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
      final resultados = await Future.wait([
        RemoteDataService.instance.list('/ConsultarReportes'),
        RemoteDataService.instance.list('/ConsultarAmbientes'),
      ]);
      if (!mounted) return;
      setState(() {
        _reportes = resultados[0];
        _ambientes = resultados[1];
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.mensaje);
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudieron cargar los reportes.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compacto = MediaQuery.sizeOf(context).width < 760;
    final pendientes = _reportes.where((r) => r['estado'] == 'pendiente').length;
    return Scaffold(
      body: Row(children: [
        Sidebar(rol: widget.rol, paginaActual: 'incidencias'),
        Expanded(child: Column(children: [
          Padding(
              padding: EdgeInsets.fromLTRB(
                  compacto ? 16 : 32, compacto ? 16 : 28, compacto ? 16 : 32, 0),
              child: PageHeader(
                title: 'Reportes de incidencias',
                subtitle: _esAdmin
                    ? '$pendientes pendientes de tu atención.'
                    : 'Reporta problemas y sigue su atención.',
                action: _puedeReportar
                    ? ElevatedButton.icon(
                        onPressed: _nuevoReporte,
                        icon: const Icon(Icons.add, color: Colors.white),
                        label: const Text('Nuevo reporte',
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
                      : _reportes.isEmpty
                          ? _mensaje('No hay reportes todavía.')
                          : RefreshIndicator(
                              onRefresh: () => _load(),
                              child: ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 8, 16, 24),
                                itemCount: _reportes.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (_, i) =>
                                    _tarjeta(_reportes[i]),
                              ),
                            )),
        ])),
      ]),
    );
  }

  Widget _tarjeta(Map<String, dynamic> r) {
    final atendido = r['estado'] == 'atendido';
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('${r['titulo']}',
                  style: GoogleFonts.dmSans(
                      fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: atendido
                    ? const Color(0xFFE3F4DC)
                    : Colors.orange.shade100,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(atendido ? 'Atendido' : 'Pendiente',
                  style: GoogleFonts.dmSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: atendido
                          ? const Color(0xFF248200)
                          : Colors.orange.shade900)),
            ),
            if (_esAdmin) ...[
              const SizedBox(width: 4),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Eliminar',
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.red, size: 20),
                  onPressed: () => _eliminar(r)),
            ],
          ]),
          if ((r['descripcion'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text('${r['descripcion']}',
                  style: GoogleFonts.dmSans(
                      fontSize: 13, color: Colors.grey.shade700)),
            ),
          const SizedBox(height: 7),
          Wrap(spacing: 14, runSpacing: 4, children: [
            if ((r['ambiente'] ?? '').toString().isNotEmpty)
              _dato(Icons.meeting_room_outlined, '${r['ambiente']}'),
            _dato(Icons.person_outline, '${r['reporta'] ?? '-'}'),
            if ((r['fechaCreacion'] ?? '').toString().isNotEmpty)
              _dato(Icons.schedule,
                  '${r['fechaCreacion'].toString().substring(0, 16)}'),
          ]),
          if (atendido) ...[
            const Divider(height: 16),
            Text('Atendió: ${r['atendidoPor'] ?? '-'}'
                    '${(r['fechaAtencion'] ?? '').toString().isNotEmpty ? ' · ${r['fechaAtencion'].toString().substring(0, 16)}' : ''}',
                style: GoogleFonts.dmSans(
                    fontSize: 12, color: Colors.grey.shade600)),
            if ((r['respuestaAdmin'] ?? '').toString().isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 5),
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: Colors.blueGrey.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text('Respuesta: ${r['respuestaAdmin']}',
                    style: GoogleFonts.dmSans(fontSize: 12.5)),
              ),
          ],
          if (!atendido && _esAdmin) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonalIcon(
                onPressed: () => _atender(r),
                icon: const Icon(Icons.check_circle_outline, size: 17),
                label: const Text('Atender'),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  Widget _dato(IconData icono, String texto) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icono, size: 14, color: Colors.grey.shade600),
          const SizedBox(width: 4),
          Text(texto,
              style:
                  GoogleFonts.dmSans(fontSize: 12, color: Colors.grey.shade700)),
        ],
      );

  Future<void> _nuevoReporte() async {
    final tituloCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    String tipo = 'Ambiente';
    int? ambienteId;

    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Nuevo reporte'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                controller: tituloCtrl,
                decoration: const InputDecoration(
                    labelText: 'Título *',
                    hintText: 'Ej. Ambiente ocupado sin reserva'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: tipo,
                decoration: const InputDecoration(labelText: 'Tipo'),
                items: const ['Ambiente', 'Equipo', 'Otro']
                    .map((t) =>
                        DropdownMenuItem(value: t, child: Text(t)))
                    .toList(),
                onChanged: (v) =>
                    setDialogState(() => tipo = v ?? 'Ambiente'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                value: ambienteId,
                isExpanded: true,
                decoration: const InputDecoration(
                    labelText: 'Ambiente (opcional)'),
                items: _ambientes
                    .map((a) => DropdownMenuItem(
                        value: a['id'] as int?,
                        child: Text('${a['descripcion']}')))
                    .toList(),
                onChanged: (v) => setDialogState(() => ambienteId = v),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: descCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                    labelText: 'Descripción',
                    hintText: 'Cuenta qué pasó...'),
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
                child: const Text('Enviar reporte')),
          ],
        ),
      ),
    );

    tituloCtrl.dispose();
    descCtrl.dispose();
    if (ok != true || !mounted) return;
    try {
      await ApiClient.instance.postForm('/RegistrarReporte', {
        'titulo': tituloCtrl.text,
        'descripcion': descCtrl.text,
        'tipo': tipo.toLowerCase(),
        if (ambienteId != null) 'ambienteId': '$ambienteId',
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('✅ Reporte enviado al administrador')));
        _load();
      }
    } on ApiException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _atender(Map<String, dynamic> r) async {
    final respCtrl = TextEditingController(text: r['respuestaAdmin'] ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Atender: ${r['titulo']}'),
        content: TextField(
          controller: respCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
              labelText: 'Respuesta para quien reportó',
              hintText: 'Ej. Revisado: se reasignó el ambiente'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar')),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Marcar atendido')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ApiClient.instance.postForm('/AtenderReporte', {
        'id': '${r['id']}',
        'respuesta': respCtrl.text,
      });
      _load();
    } on ApiException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.mensaje)));
    }
  }

  Future<void> _eliminar(Map<String, dynamic> r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Eliminar reporte'),
        content: Text('¿Eliminar "${r['titulo']}"? No se puede deshacer.'),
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
      await ApiClient.instance
          .postForm('/EliminarReporte', {'id': '${r['id']}'});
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
