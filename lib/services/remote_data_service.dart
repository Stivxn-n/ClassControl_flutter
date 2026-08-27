import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Servicio para las pantallas que consumen listados JSON del backend.
///
/// Incluye MODO OFFLINE: cada respuesta exitosa se guarda localmente y,
/// si el servidor no responde (sin internet, backend caído), se devuelve
/// la última copia guardada para que la app siga siendo útil.
class RemoteDataService {
  RemoteDataService._();
  static final RemoteDataService instance = RemoteDataService._();

  final ApiClient _api = ApiClient.instance;

  /// Vale [true] cuando la última consulta se sirvió desde la caché
  /// local por falta de conexión con el servidor.
  final ValueNotifier<bool> usandoCache = ValueNotifier<bool>(false);

  Future<List<Map<String, dynamic>>> list(String endpoint) async {
    try {
      final data = await _api.get(endpoint);
      if (data is! List) {
        usandoCache.value = false;
        return <Map<String, dynamic>>[];
      }
      final lista = data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
      usandoCache.value = false;
      await _guardarCache(endpoint, lista);
      return lista;
    } on ApiException {
      // El servidor respondió con un error real (403, 500, sesión vencida):
      // no lo tapamos con datos viejos.
      usandoCache.value = false;
      rethrow;
    } catch (_) {
      // Fallo de red / servidor caído: intentamos la última copia local.
      final lista = await _cacheDe(endpoint);
      if (lista != null) {
        usandoCache.value = true;
        return lista;
      }
      usandoCache.value = false;
      rethrow;
    }
  }

  Future<void> _guardarCache(
      String endpoint, List<Map<String, dynamic>> lista) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('cache_$endpoint', jsonEncode(lista));
    } catch (_) {
      // Si no se puede persistir, simplemente no hay respaldo.
    }
  }

  Future<List<Map<String, dynamic>>?> _cacheDe(String endpoint) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final crudo = prefs.getString('cache_$endpoint');
      if (crudo == null || crudo.isEmpty) return null;
      final decodificado = jsonDecode(crudo);
      if (decodificado is! List) return null;
      return decodificado
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return null;
    }
  }
}
