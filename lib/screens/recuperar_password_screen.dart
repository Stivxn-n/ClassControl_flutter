import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/api_client.dart';

class RecuperarPasswordScreen extends StatefulWidget {
  const RecuperarPasswordScreen({super.key});
  @override
  State<RecuperarPasswordScreen> createState() =>
      _RecuperarPasswordScreenState();
}

class _RecuperarPasswordScreenState extends State<RecuperarPasswordScreen> {
  final _emailCtrl = TextEditingController();
  final _documentoCtrl = TextEditingController();
  bool _cargando = false;
  String? _claveTemporal;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _documentoCtrl.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    final correo = _emailCtrl.text.trim();
    final documento = _documentoCtrl.text.trim();
    if (correo.isEmpty || documento.isEmpty) {
      setState(() => _error = 'Completa los dos campos.');
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await ApiClient.instance.postForm('/RecuperarPassword', {
        'correo': correo,
        'identificacion': documento,
      });
      final clave = (r as Map)['claveTemporal']?.toString();
      if (!mounted) return;
      if (clave == null || clave.isEmpty) {
        setState(() {
          _cargando = false;
          _error = 'Respuesta inesperada del servidor.';
        });
        return;
      }
      setState(() {
        _cargando = false;
        _claveTemporal = clave;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = e.mensaje;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _cargando = false;
        _error = 'No se pudo conectar. Revisa tu conexión e intenta de nuevo.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F9F6),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            width: 460,
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 24,
                    offset: const Offset(0, 8))
              ],
            ),
            child: _claveTemporal != null ? _panelExito() : _formulario(),
          ),
        ),
      ),
    );
  }

  Widget _logo() => Center(
        child: Container(
          width: 64,
          height: 64,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF39A900).withOpacity(0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Image.asset('assets/images/classcontrol_logo_cropped.png',
              fit: BoxFit.contain),
        ),
      );

  Widget _campo(TextEditingController ctrl, String etiqueta, IconData icono,
          String hint,
          {TextInputType tipo = TextInputType.text}) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(etiqueta,
            style:
                GoogleFonts.dmSans(fontSize: 13, fontWeight: FontWeight.w500)),
        const SizedBox(height: 6),
        TextFormField(
          controller: ctrl,
          keyboardType: tipo,
          decoration: InputDecoration(
            prefixIcon: Icon(icono),
            hintText: hint,
            border:
                OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          ),
        ),
      ]);

  Widget _formulario() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _logo(),
        const SizedBox(height: 20),
        Center(
            child: Text('Recuperar contraseña',
                style: GoogleFonts.dmSans(
                    fontSize: 20, fontWeight: FontWeight.w700))),
        const SizedBox(height: 8),
        Center(
            child: Text(
                'Verifica tu identidad con tu correo y tu documento; te mostraremos una contraseña temporal.',
                textAlign: TextAlign.center,
                style:
                    GoogleFonts.dmSans(fontSize: 13, color: Colors.grey[500]))),
        const SizedBox(height: 24),
        _campo(_emailCtrl, 'Correo o usuario', Icons.mail_outline,
            'ejemplo@sena.edu.co',
            tipo: TextInputType.emailAddress),
        const SizedBox(height: 16),
        _campo(_documentoCtrl, 'Número de documento', Icons.badge_outlined,
            'Tu documento de identidad',
            tipo: TextInputType.number),
        if (_error != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.red.shade50,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(_error!,
                    style: GoogleFonts.dmSans(
                        fontSize: 12.5, color: Colors.red.shade900)),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _cargando ? null : _enviar,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF39A900),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: _cargando
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2))
                : Text('Obtener contraseña temporal',
                    style: GoogleFonts.dmSans(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
          ),
        ),
        const SizedBox(height: 16),
        Center(
          child: TextButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back, size: 16),
            label: Text('Volver al inicio de sesión',
                style: GoogleFonts.dmSans(fontSize: 13)),
          ),
        ),
      ],
    );
  }

  Widget _panelExito() {
    return Column(
      children: [
        _logo(),
        const SizedBox(height: 20),
        Text('Tu contraseña temporal',
            style:
                GoogleFonts.dmSans(fontSize: 19, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text('Guárdala ahora y úsala para iniciar sesión.',
            textAlign: TextAlign.center,
            style: GoogleFonts.dmSans(fontSize: 13, color: Colors.grey[500])),
        const SizedBox(height: 22),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(
            color: const Color(0xFFE3F4DC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF39A900), width: 1.2),
          ),
          child: SelectableText(_claveTemporal!,
              textAlign: TextAlign.center,
              style: GoogleFonts.dmMono(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 3,
                  color: const Color(0xFF1B5E20))),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: _claveTemporal!));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                content: Text('Contraseña copiada al portapapeles')));
          },
          icon: const Icon(Icons.copy, size: 17),
          label: const Text('Copiar'),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context),
          style: FilledButton.styleFrom(backgroundColor: const Color(0xFF39A900)),
          icon: const Icon(Icons.login, size: 18),
          label: Text('Ir a iniciar sesión',
              style: GoogleFonts.dmSans(fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }
}
