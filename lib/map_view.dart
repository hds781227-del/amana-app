import 'package:flutter_map/flutter_map.dart' as osm;
import 'package:google_maps_flutter/google_maps_flutter.dart' as g;
import 'package:latlong2/latlong.dart' as ll;
import 'package:material_ui/material_ui.dart';

/// Vraie carte Google Maps (choix de la direction le 16/12, remarque 43)
/// quand l'APK a ete construit avec une cle Google Maps
/// (--dart-define=GOOGLE_MAPS=true) ; sinon carte OpenStreetMap.
const useGoogleMaps = bool.fromEnvironment('GOOGLE_MAPS');

/// Un point sur la carte.
class MapPin {
  final double lat, lng;
  final String label;
  final Color color;
  const MapPin(this.lat, this.lng, this.label, this.color);
}

/// Carte simple : centre, zoom et epingles. [interactive] = false pour une
/// carte d'illustration qu'on ne peut pas deplacer.
class AmanaMap extends StatelessWidget {
  final double lat, lng;
  final double zoom;
  final List<MapPin> pins;
  final bool interactive;
  const AmanaMap({
    super.key,
    required this.lat,
    required this.lng,
    this.zoom = 15,
    this.pins = const [],
    this.interactive = true,
  });

  static double _hue(Color c) => HSVColor.fromColor(c).hue;

  @override
  Widget build(BuildContext context) {
    if (useGoogleMaps) {
      return g.GoogleMap(
        initialCameraPosition: g.CameraPosition(
          target: g.LatLng(lat, lng),
          zoom: zoom,
        ),
        mapToolbarEnabled: false,
        zoomControlsEnabled: interactive,
        myLocationButtonEnabled: false,
        compassEnabled: false,
        scrollGesturesEnabled: interactive,
        zoomGesturesEnabled: interactive,
        rotateGesturesEnabled: false,
        tiltGesturesEnabled: false,
        liteModeEnabled: false,
        markers: {
          for (final p in pins)
            g.Marker(
              markerId: g.MarkerId(p.label),
              position: g.LatLng(p.lat, p.lng),
              infoWindow: g.InfoWindow(title: p.label),
              icon: g.BitmapDescriptor.defaultMarkerWithHue(_hue(p.color)),
            ),
        },
      );
    }
    return osm.FlutterMap(
      options: osm.MapOptions(
        initialCenter: ll.LatLng(lat, lng),
        initialZoom: zoom,
        interactionOptions: osm.InteractionOptions(
          flags: interactive
              ? osm.InteractiveFlag.all
              : osm.InteractiveFlag.none,
        ),
      ),
      children: [
        osm.TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.tappaulamana.amanaApp',
        ),
        osm.MarkerLayer(
          markers: [
            for (final p in pins)
              osm.Marker(
                point: ll.LatLng(p.lat, p.lng),
                width: 64,
                height: 64,
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: p.color,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        p.label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Icon(Icons.location_on, size: 34, color: p.color),
                  ],
                ),
              ),
          ],
        ),
        osm.SimpleAttributionLayer(
          builder: (_) => const Text(
            '© OpenStreetMap contributors',
            style: TextStyle(fontSize: 11),
          ),
        ),
      ],
    );
  }
}
