import 'package:cloud_firestore/cloud_firestore.dart';

class MarkersRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CollectionReference _col = FirebaseFirestore.instance.collection(
    'markers',
  );

  Future<void> saveMarker(
    double lat,
    double lng,
    String userId,
    String title,
    String snippet, {
    List<String>? tags,
  }) async {
    final normalized =
        (tags ?? [])
            .map((t) => t.trim().toLowerCase())
            .where((t) => t.isNotEmpty)
            .toSet()
            .toList();
    await _col.add({
      'userId': userId,
      'latitude': lat,
      'longitude': lng,
      'title': title,
      'snippet': snippet,
      'tags': normalized,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  /// Return raw documents for a single user
  Future<List<Map<String, dynamic>>> loadUserMarkers(String userId) async {
    final snapshot = await _col.where('userId', isEqualTo: userId).get();
    return snapshot.docs.map((d) {
      final data = d.data() as Map<String, dynamic>;
      return {'id': d.id, ...data};
    }).toList();
  }

  /// Load all markers (or you can filter by userId if needed)
  Future<List<Map<String, dynamic>>> loadAllMarkers(String userId) async {
    // If you want only the user's markers, filter by userId:
    final snapshot = await _col.where('userId', isEqualTo: userId).get();
    return snapshot.docs.map((d) {
      final data = d.data() as Map<String, dynamic>;
      return {'id': d.id, ...data};
    }).toList();
  }

  Future<void> updateMarker(
    String id,
    String? title,
    String? snippet,
    List<String>? tags,
  ) async {
    if (id.isEmpty) return;

    final Map<String, dynamic> updates = {};
    if (title != null) updates['title'] = title;
    if (snippet != null) updates['snippet'] = snippet;

    if (updates.isEmpty) return;

    updates['updatedAt'] = FieldValue.serverTimestamp();

    await _col.doc(id).update(updates);
  }

  Future<void> deleteMarker(String id) async {
    if (id.isEmpty) return;
    await _col.doc(id).delete();
  }

  Future<List<Map<String, dynamic>>> searchByTag(
    String tag, {
    String? userId,
  }) async {
    final normalized = tag.trim().toLowerCase();
    if (normalized.isEmpty) return [];

    Query query = _col.where('tags', arrayContains: normalized);
    if (userId != null && userId.isNotEmpty) {
      query = query.where('userId', isEqualTo: userId);
    }

    final snapshot = await query.get();
    return snapshot.docs.map((d) {
      final data = d.data() as Map<String, dynamic>;
      return {'id': d.id, ...data};
    }).toList();
  }
}
