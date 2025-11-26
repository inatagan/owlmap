import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as latlng;
import 'package:owlmap/application/geolocator_controller.dart';
import 'package:owlmap/application/user_controller.dart';
import 'package:owlmap/presentation/user_profile.dart';
import 'package:owlmap/presentation/welcome_screen.dart';
import 'package:owlmap/application/markers_controller.dart';
import 'package:quickalert/quickalert.dart';
import 'package:owlmap/presentation/markers_screen.dart';

final appKey = GlobalKey();

class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key});
  static String id = 'maps_screen';

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final MarkersController _markersController = MarkersController();
  final UserController _userController = UserController();
  final GeolocatorController _geolocatorController = GeolocatorController();
  late User loggedInUser;
  List<Marker> _fmMarkers = [];

  // novo: controller do mapa e zoom atual
  final MapController _mapController = MapController();
  double _mapZoom = 14.0;

  latlng.LatLng _initialCenter = latlng.LatLng(
    37.42796133580664,
    -122.085749655962,
  );
  double _initialZoom = 14.0;

  @override
  void initState() {
    super.initState();
    loggedInUser = _userController.getCurrentUser();
    // carregar marcadores do backend e converter para flutter_map Marker
    _loadMarkers();
    // define o centro inicial a partir da posição do dispositivo (não bloqueia a UI)
    _setInitialPosition();
  }

  /// Obtém a posição atual e centraliza o mapa
  Future<void> _setInitialPosition() async {
    try {
      final position = await _geolocatorController.determinePosition();
      final center = latlng.LatLng(position.latitude, position.longitude);
      setState(() {
        _initialCenter = center;
      });
      // se o mapa já estiver inicializado, move o controller para a posição atual
      try {
        _mapController.move(center, _mapZoom);
      } catch (_) {
        // ignora se o controller ainda não estiver pronto
      }
    } catch (e) {
      // opcional: mostrar erro ou manter o centro padrão
      // QuickAlert.show(context: context, type: QuickAlertType.error, text: 'Não foi possível obter a posição: $e');
    }
  }

  Future<void> _loadMarkers() async {
    final userId = _userController.getCurrentUser().uid;
    final saved = await _markersController.loadUserMarkers(userId);
    setState(() {
      _fmMarkers =
          saved.map((m) {
            final lat = (m['latitude'] as num).toDouble();
            final lng = (m['longitude'] as num).toDouble();
            return Marker(
              point: latlng.LatLng(lat, lng),
              width: 40,
              height: 40,
              // ao tocar no marcador, navega para a tela de marcadores
              builder:
                  (ctx) => GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        MarkersScreen.id,
                        arguments: m, // passa os dados do marcador para a tela
                      );
                    },
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.red,
                      size: 36,
                    ),
                  ),
            );
          }).toList();
    });
  }

  Future<void> _loadMarkersByTag(tag) async {
    final userId = _userController.getCurrentUser().uid;
    final saved = await _markersController.searchByTag(tag);
    setState(() {
      _fmMarkers =
          saved.map((m) {
            final lat = (m['latitude'] as num).toDouble();
            final lng = (m['longitude'] as num).toDouble();
            return Marker(
              point: latlng.LatLng(lat, lng),
              width: 40,
              height: 40,
              // ao tocar no marcador, navega para a tela de marcadores
              builder:
                  (ctx) => GestureDetector(
                    onTap: () {
                      Navigator.pushNamed(
                        context,
                        MarkersScreen.id,
                        arguments: m, // passa os dados do marcador para a tela
                      );
                    },
                    child: const Icon(
                      Icons.location_on,
                      color: Colors.red,
                      size: 36,
                    ),
                  ),
            );
          }).toList();
    });
  }

  /// Adiciona um marcador ao mapa e tenta salvar no backend
  void _addMarker(
    latlng.LatLng point, {
    String title = 'Marcador',
    String snippet = '',
  }) async {
    // adiciona localmente para resposta imediata na UI
    setState(() {
      _fmMarkers.add(
        Marker(
          point: point,
          width: 40,
          height: 40,
          // marcadores recém-criados também abrem a tela de marcadores ao tocar
          builder:
              (ctx) => GestureDetector(
                onTap: () {
                  Navigator.pushNamed(
                    context,
                    MarkersScreen.id,
                    arguments: {
                      'latitude': point.latitude,
                      'longitude': point.longitude,
                      'title': title,
                      'snippet': snippet,
                    },
                  );
                },
                child: const Icon(
                  Icons.location_on,
                  color: Colors.red,
                  size: 36,
                ),
              ),
        ),
      );
    });

    // tenta salvar no backend (Firestore) e mostra erro se falhar
    try {
      final userId = _userController.getCurrentUser().uid;
      await _markersController.saveMarker(
        point.latitude,
        point.longitude,
        userId,
        title,
        snippet,
      );
    } catch (e) {
      QuickAlert.show(
        context: context,
        type: QuickAlertType.error,
        text: 'Erro ao salvar marcador: ${e.toString()}',
      );
    }
  }

  /// Exibe diálogo para inserir título/nota e salva um marcador na posição atual
  Future<void> _showSaveLocationDialog() async {
    String title = '';
    String snippet = '';
    String tagsInput = ''; // comma-separated

    await QuickAlert.show(
      context: context,
      type: QuickAlertType.custom,
      barrierDismissible: true,
      confirmBtnText: 'Salvar',
      widget: Column(
        children: [
          TextFormField(
            decoration: const InputDecoration(hintText: 'Título'),
            onChanged: (v) => title = v,
          ),
          TextFormField(
            decoration: const InputDecoration(hintText: 'Descrição'),
            onChanged: (v) => snippet = v,
          ),
          TextFormField(
            decoration: const InputDecoration(
              hintText: 'Tags (ex: ave, mata, raro)',
            ),
            onChanged: (v) => tagsInput = v,
          ),
        ],
      ),
      onConfirmBtnTap: () async {
        final tags =
            tagsInput
                .split(',')
                .map((t) => t.trim().toLowerCase())
                .where((t) => t.isNotEmpty)
                .toSet()
                .toList();
        try {
          final position = await _geolocatorController.determinePosition();
          await _markersController.saveMarker(
            position.latitude,
            position.longitude,
            loggedInUser.uid,
            title,
            snippet,
            tags: tags,
          );
        } catch (e) {
          await QuickAlert.show(
            context: context,
            type: QuickAlertType.error,
            text: 'Erro ao salvar: ${e.toString()}',
          );
          return;
        }

        Navigator.pop(context);
        await Future.delayed(const Duration(milliseconds: 500));
        await QuickAlert.show(
          context: context,
          type: QuickAlertType.success,
          text: "Marcador salvo",
        );
        await _loadMarkers(); // recarrega para pegar tags
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: appKey,
      appBar: AppBar(
        centerTitle: true,
        title: const Text('OwlMap (OSM)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            onPressed: () async {
              Navigator.pushNamed(context, UserProfileScreen.id);
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await _auth.signOut();
              Navigator.pushNamed(context, WelcomeScreen.id);
            },
          ),
        ],
      ),
      body: FlutterMap(
        mapController: _mapController, // <-- adiciona controller
        options: MapOptions(
          center: _initialCenter,
          zoom: _initialZoom,
          // Apenas adiciona marcador com toque longo (long press)
          onLongPress: (tapPosition, point) => _addMarker(point),
          onPositionChanged: (mapPosition, hasGesture) {
            // mantem o zoom atual para usar no move
            setState(() {
              _mapZoom = mapPosition.zoom ?? _mapZoom;
            });
          },
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://{s}.tile.openstreetmap.org/{z}/{x}/{y}.png',
            subdomains: const ['a', 'b', 'c'],
            userAgentPackageName: 'com.example.owlmap',
          ),
          MarkerLayer(markers: _fmMarkers),
        ],
      ),

      bottomNavigationBar: BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            IconButton(
              icon: Icon(Icons.add_location),
              tooltip: 'Save Location',
              onPressed: _showSaveLocationDialog,
            ),
            IconButton(
              icon: Icon(Icons.location_history),
              tooltip: 'Load Saved Locations',
              onPressed: () async {
                _fmMarkers = await _markersController.loadAllMarkers(
                  loggedInUser.uid,
                  context,
                );
                setState(() {});
              },
            ),
            IconButton(
              icon: Icon(Icons.search),
              tooltip: 'Search for tags',
              onPressed: () async {
                String tagsInput = ''; // comma-separated

                QuickAlert.show(
                  context: context,
                  type: QuickAlertType.custom,
                  barrierDismissible: true,
                  confirmBtnText: 'Search',
                  widget: Column(
                    children: [
                      TextFormField(
                        decoration: const InputDecoration(
                          hintText: 'Tags (ex: ave, mata, raro)',
                        ),
                        onChanged: (v) => tagsInput = v,
                      ),
                    ],
                  ),
                  onConfirmBtnTap: () async {
                    final tags =
                        tagsInput
                            .split(',')
                            .map((t) => t.trim().toLowerCase())
                            .where((t) => t.isNotEmpty)
                            .toSet()
                            .toList();
                    try {
                      await _markersController.searchByTag(tagsInput);
                    } catch (e) {
                      await QuickAlert.show(
                        context: context,
                        type: QuickAlertType.error,
                        text: 'Erro ao salvar: ${e.toString()}',
                      );
                      return;
                    }

                    Navigator.pop(context);
                    await Future.delayed(const Duration(milliseconds: 500));
                    await QuickAlert.show(
                      context: context,
                      type: QuickAlertType.success,
                      text: "Tags encontradas",
                    );
                    await _loadMarkersByTag(tags); // recarrega para pegar tags
                  },
                );
                setState(() {});
              },
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Ir para posição atual',
        child: const Icon(Icons.my_location),
        onPressed: () async {
          try {
            final position = await _geolocatorController.determinePosition();
            final target = latlng.LatLng(position.latitude, position.longitude);
            // centraliza o mapa
            _mapController.move(target, _mapZoom);
            // adiciona marcador na posição atual e salva no backend
            _addMarker(target, title: 'Local Atual', snippet: '');
          } catch (e) {
            await QuickAlert.show(
              context: context,
              type: QuickAlertType.error,
              text: 'Não foi possível obter a posição: ${e.toString()}',
            );
          }
        },
      ),
    );
  }
}
