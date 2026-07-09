import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'theme/app_theme.dart';
import 'config/app_config.dart';

class MapScreen extends StatefulWidget {
  final String blindUserId;

  MapScreen({required this.blindUserId});

  @override
  _MapScreenState createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  LatLng? location;
  String? address;
  bool isLoadingAddress = true;
  GoogleMapController? mapController;

  bool get _showMap => !kIsWeb || AppConfig.enableGoogleMapsOnWeb;

  @override
  void initState() {
    super.initState();
    _getLocation();
  }

  void _getLocation() {
    FirebaseFirestore.instance
        .collection('live_locations')
        .doc(widget.blindUserId)
        .snapshots()
        .listen((doc) async {
      if (doc.exists && doc.data() != null) {
        double? lat = doc.get('latitude');
        double? lng = doc.get('longitude');
        if (lat != null && lng != null) {
          setState(() {
            location = LatLng(lat, lng);
            address = doc.get('address') ?? 'Fetching address...';
            isLoadingAddress = false;
          });

          mapController?.animateCamera(
            CameraUpdate.newLatLng(location!),
          );
        }
      }
    });
  }

  void _onMapCreated(GoogleMapController controller) {
    mapController = controller;
  }

  Widget _buildWebLocationPanel() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.location_on, size: 64, color: AppColors.primary.withOpacity(0.7)),
            const SizedBox(height: 16),
            Text(
              address ?? 'Location not available',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
            ),
            if (location != null) ...[
              const SizedBox(height: 12),
              Text('Lat: ${location!.latitude.toStringAsFixed(6)}'),
              Text('Lng: ${location!.longitude.toStringAsFixed(6)}'),
            ],
            const SizedBox(height: 24),
            Text(
              'Enable Maps JavaScript API in Google Cloud Console to view the map on Chrome.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Live Location"),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () {
              setState(() {
                isLoadingAddress = true;
                _getLocation();
              });
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.06),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.location_on, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: isLoadingAddress
                      ? const LinearProgressIndicator()
                      : Text(
                          address ?? 'Location not available',
                          style: const TextStyle(fontSize: 15),
                        ),
                ),
              ],
            ),
          ),
          Expanded(
            child: location == null
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text(
                          'Loading location...',
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ],
                    ),
                  )
                : _showMap
                    ? GoogleMap(
                        onMapCreated: _onMapCreated,
                        initialCameraPosition: CameraPosition(
                          target: location!,
                          zoom: 16,
                        ),
                        markers: {
                          Marker(
                            markerId: const MarkerId("blind"),
                            position: location!,
                            infoWindow: InfoWindow(
                              title: "Current Location",
                              snippet: address,
                            ),
                            icon: BitmapDescriptor.defaultMarkerWithHue(
                              BitmapDescriptor.hueAzure,
                            ),
                          ),
                        },
                        myLocationEnabled: !kIsWeb,
                        myLocationButtonEnabled: !kIsWeb,
                      )
                    : _buildWebLocationPanel(),
          ),
        ],
      ),
    );
  }
}
