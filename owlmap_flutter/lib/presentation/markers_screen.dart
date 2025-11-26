import 'package:flutter/material.dart';
import 'package:quickalert/quickalert.dart';
import 'package:owlmap/application/markers_controller.dart';
import 'package:owlmap/application/user_controller.dart';

class MarkersScreen extends StatefulWidget {
  const MarkersScreen({super.key});
  static const String id = 'markers_screen';

  @override
  State<MarkersScreen> createState() => _MarkersScreenState();
}

class _MarkersScreenState extends State<MarkersScreen> {
  final MarkersController _markersController = MarkersController();
  final UserController _userController = UserController();

  List<Map<String, dynamic>> _markers = [];
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    try {
      final uid = _userController.getCurrentUser().uid;
      final saved = await _markersController.loadUserMarkers(uid);
      setState(() => _markers = saved);
    } catch (e) {
      await QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        text: 'Erro ao carregar marcadores: ${e.toString()}',
      );
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _showEditDialog(Map<String, dynamic> doc) async {
    String title = doc['title'] ?? '';
    String snippet = doc['snippet'] ?? '';

    await QuickAlert.show(
      context: context,
      type: QuickAlertType.custom,
      barrierDismissible: true,
      confirmBtnText: 'Atualizar',
      cancelBtnText: 'Cancelar',
      widget: Column(
        children: [
          TextFormField(
            initialValue: title,
            decoration: const InputDecoration(labelText: 'Título'),
            onChanged: (v) => title = v,
          ),
          TextFormField(
            initialValue: snippet,
            decoration: const InputDecoration(labelText: 'Descrição'),
            onChanged: (v) => snippet = v,
          ),
        ],
      ),
      onConfirmBtnTap: () async {
        if (title.trim().isEmpty) {
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.error,
            text: 'Título não pode ficar vazio',
          );
          return;
        }
        try {
          // assumindo que updateMarker existe no controller
          await _markersController.updateMarker(
            doc['id'],
            title.trim(),
            snippet.trim(),
          );
          Navigator.pop(context);
          await _refresh();
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.success,
            text: 'Marcador atualizado',
          );
        } catch (e) {
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.error,
            text: e.toString(),
          );
        }
      },
    );
  }

  Future<void> _confirmDelete(Map<String, dynamic> doc) async {
    await QuickAlert.show(
      context: context,
      type: QuickAlertType.confirm,
      title: 'Excluir marcador',
      text: 'Deseja excluir "${doc['title'] ?? 'sem título'}"?',
      onConfirmBtnTap: () async {
        try {
          final id = doc['id'];
          final lat = doc['latitude'];
          final lng = doc['longitude'];
          await _markersController.deleteMarker(id, lat, lng);
          Navigator.pop(context);
          await _refresh();
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.success,
            text: 'Marcador excluído',
          );
        } catch (e) {
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.error,
            text: e.toString(),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meus Marcadores'),
        actions: [
          IconButton(icon: const Icon(Icons.refresh), onPressed: _refresh),
        ],
      ),
      body:
          _loading
              ? const Center(child: CircularProgressIndicator())
              : _markers.isEmpty
              ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: const [
                    Icon(Icons.location_off, size: 64, color: Colors.grey),
                    SizedBox(height: 12),
                    Text(
                      'Nenhum marcador salvo',
                      style: TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              )
              : RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.separated(
                  padding: const EdgeInsets.all(8),
                  itemCount: _markers.length,
                  separatorBuilder: (_, __) => const Divider(),
                  itemBuilder: (context, i) {
                    final m = _markers[i];
                    final title = (m['title'] as String?) ?? 'Sem título';
                    final snippet = (m['snippet'] as String?) ?? '';
                    final lat = (m['latitude'] as num?)?.toDouble();
                    final lng = (m['longitude'] as num?)?.toDouble();
                    final created =
                        m['createdAt'] != null ? m['createdAt'].toString() : '';

                    return ListTile(
                      leading: const Icon(Icons.location_on, color: Colors.red),
                      title: Text(title),
                      subtitle: Text(
                        '$snippet\n${lat?.toStringAsFixed(6) ?? '-'}, ${lng?.toStringAsFixed(6) ?? '-'}',
                      ),
                      isThreeLine: true,
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.edit),
                            onPressed: () => _showEditDialog(m),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => _confirmDelete(m),
                          ),
                        ],
                      ),
                      onTap: () {
                        // opcional: navegar de volta para o mapa e centralizar (implemente se quiser)
                      },
                      onLongPress: () => _showEditDialog(m),
                    );
                  },
                ),
              ),
    );
  }
}
