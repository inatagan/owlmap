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

  // se a tela recebeu um marcador via Navigator.arguments (tocar no marcador)
  Map<String, dynamic>? _initialMarkerArg;
  bool _showSingle = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_showSingle) _refresh();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialMarkerArg == null) {
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic>) {
        _initialMarkerArg = args;
        _showSingle = true;
        setState(() {}); // atualiza UI
      }
    }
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
    String title = (doc['title'] ?? '') as String;
    String snippet = (doc['snippet'] ?? '') as String;
    String tagsJoined =
        (doc['tags'] as List<dynamic>?)?.map((t) => t.toString()).join(', ') ??
        '';

    await QuickAlert.show(
      context: context,
      type: QuickAlertType.custom,
      barrierDismissible: true,
      title: 'Editar marcador',
      confirmBtnText: 'Atualizar',
      cancelBtnText: 'Apagar',
      widget: SingleChildScrollView(
        child: Column(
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
            TextFormField(
              initialValue: tagsJoined,
              decoration: const InputDecoration(
                labelText: 'Tags (separadas por vírgula)',
              ),
              onChanged: (v) => tagsJoined = v,
            ),
          ],
        ),
      ),
      onConfirmBtnTap: () async {
        final id = doc['id'] as String?;
        if (id == null) {
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.error,
            text: 'Impossível atualizar: id do marcador ausente.',
          );
          return;
        }
        final tags =
            tagsJoined
                .split(',')
                .map((t) => t.trim().toLowerCase())
                .where((t) => t.isNotEmpty)
                .toSet()
                .toList();
        try {
          await _markersController.updateMarker(
            id,
            title.trim(),
            snippet.trim(),
            tags,
          );
          Navigator.pop(context);
          if (_showSingle) {
            // atualizar o argumento exibido
            _initialMarkerArg = {
              ...doc,
              'title': title.trim(),
              'snippet': snippet.trim(),
              'tags': tags,
            };
            setState(() {});
          } else {
            await _refresh();
          }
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
      onCancelBtnTap: () async {
        // usa cancelar como apagar (com confirmação)
        final id = doc['id'] as String?;
        if (id == null) {
          Navigator.pop(context);
          return;
        }
        await QuickAlert.show(
          context: context,
          type: QuickAlertType.confirm,
          title: 'Excluir marcador',
          text: 'Deseja excluir "${doc['title'] ?? 'sem título'}"?',
          onConfirmBtnTap: () async {
            try {
              await _markersController.deleteMarker(
                id,
                _userController.getCurrentUser().uid,
                context,
              );
              Navigator.pop(context); // fecha confirmação
              if (_showSingle) {
                Navigator.pop(context); // volta ao mapa
              } else {
                await _refresh();
              }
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
      },
    );
  }

  Widget _singleMarkerView(Map<String, dynamic> m) {
    final title = (m['title'] as String?) ?? 'Sem título';
    final snippet = (m['snippet'] as String?) ?? '';
    final lat = (m['latitude'] as num?)?.toDouble();
    final lng = (m['longitude'] as num?)?.toDouble();
    final tags =
        (m['tags'] as List<dynamic>?)?.map((t) => t.toString()).toList() ?? [];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(snippet),
          const SizedBox(height: 12),
          if (lat != null && lng != null)
            Text(
              'Coordenadas: ${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}',
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: tags.map((t) => Chip(label: Text('#$t'))).toList(),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              ElevatedButton.icon(
                icon: const Icon(Icons.edit),
                label: const Text('Editar'),
                onPressed: () => _showEditDialog(m),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                icon: const Icon(Icons.delete),
                label: const Text('Apagar'),
                onPressed: () async {
                  final id = m['id'] as String?;
                  if (id == null) return;
                  try {
                    await _markersController.deleteMarker(
                      id,
                      _userController.getCurrentUser().uid,
                      context,
                    );
                    Navigator.pop(context);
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
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // modo single se o argumento foi passado; caso contrário lista completa
    if (_showSingle && _initialMarkerArg != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Detalhes do Marcador')),
        body: SingleChildScrollView(
          child: _singleMarkerView(_initialMarkerArg!),
        ),
      );
    }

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
                    final tags =
                        (m['tags'] as List<dynamic>?)
                            ?.map((t) => t.toString())
                            .toList() ??
                        [];

                    return ListTile(
                      leading: const Icon(Icons.location_on, color: Colors.red),
                      title: Text(title),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(snippet),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            children:
                                tags
                                    .map(
                                      (t) => Chip(
                                        label: Text(
                                          '#$t',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    )
                                    .toList(),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '${lat?.toStringAsFixed(6) ?? '-'}, ${lng?.toStringAsFixed(6) ?? '-'}',
                          ),
                        ],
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
                            onPressed: () async {
                              final id = m['id'] as String?;
                              if (id == null) return;
                              await QuickAlert.show(
                                context: context,
                                type: QuickAlertType.confirm,
                                title: 'Excluir marcador',
                                text:
                                    'Deseja excluir "${m['title'] ?? 'sem título'}"?',
                                onConfirmBtnTap: () async {
                                  try {
                                    await _markersController.deleteMarker(
                                      id,
                                      _userController.getCurrentUser().uid,
                                      context,
                                    );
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
                            },
                          ),
                        ],
                      ),
                      onTap: () {
                        Navigator.pushNamed(
                          context,
                          MarkersScreen.id,
                          arguments: m,
                        );
                      },
                      onLongPress: () => _showEditDialog(m),
                    );
                  },
                ),
              ),
    );
  }
}
