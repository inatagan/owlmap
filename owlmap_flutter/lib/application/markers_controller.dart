import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:owlmap/data/markers_repository.dart';
import 'package:quickalert/quickalert.dart';

class MarkersController extends ChangeNotifier {
  final MarkersRepository _markersRepository = MarkersRepository();
  List<Marker> markers = [];

  Future<void> saveMarker(
    double lat,
    double lng,
    String userId,
    String title,
    String snippet, {
    List<String>? tags,
  }) async {
    await _markersRepository.saveMarker(
      lat,
      lng,
      userId,
      title,
      snippet,
      tags: tags,
    );
    notifyListeners();
  }

  /// Returns raw marker documents from Firestore as List<Map>
  Future<List<Map<String, dynamic>>> loadUserMarkers(String userId) async {
    return await _markersRepository.loadUserMarkers(userId);
  }

  /// Returns a list of flutter_map Marker widgets (used directly in the UI)
  Future<List<Marker>> loadAllMarkers(
    String userId,
    BuildContext context,
  ) async {
    try {
      final docs = await _markersRepository.loadAllMarkers(userId);
      final fmMarkers =
          docs.map((m) {
            final lat = (m['latitude'] as num).toDouble();
            final lng = (m['longitude'] as num).toDouble();
            return Marker(
              point: latlng.LatLng(lat, lng),
              width: 40,
              height: 40,
              builder:
                  (ctx) => const Icon(
                    Icons.location_on,
                    color: Colors.red,
                    size: 36,
                  ),
            );
          }).toList();
      markers = fmMarkers;
      notifyListeners();
      return fmMarkers;
    } catch (e) {
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        text: 'Erro ao carregar marcadores: ${e.toString()}',
      );
      return [];
    }
  }

  Future<void> updateMarker(
    String markerId,
    String title,
    String snippet,
  ) async {
    try {
      await _markersRepository.updateMarker(
        markerId,
        title: title,
        snippet: snippet,
      );
      notifyListeners();
    } catch (e) {
      rethrow;
    }
  }

  Future<void> deleteMarker(
    String markerId,
    String userId,
    BuildContext context,
  ) async {
    try {
      await _markersRepository.deleteMarker(markerId);
      await loadAllMarkers(userId, context);
      QuickAlert.show(
        context: context,
        type: QuickAlertType.success,
        text: 'Marcador excluído com sucesso',
      );
    } catch (e) {
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        text: 'Erro ao excluir marcador: ${e.toString()}',
      );
    }
  }

  Future<List<Map<String, dynamic>>> searchByTag(String tag) async {
    final normalized = tag.trim().toLowerCase();
    if (normalized.isEmpty) return [];
    return await _markersRepository.searchByTag(normalized);
  }
}
