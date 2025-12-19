import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
  late GoogleMapController mapController;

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

          // Animate camera to new position
          mapController.animateCamera(
            CameraUpdate.newLatLng(location!),
          );
        }
      }
    });
  }

  void _onMapCreated(GoogleMapController controller) {
    mapController = controller;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Live Location"),
        actions: [
          IconButton(
            icon: Icon(Icons.refresh),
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
            padding: EdgeInsets.all(12),
            color: Colors.blue[50],
            child: Row(
              children: [
                Icon(Icons.location_on, color: Colors.blue),
                SizedBox(width: 8),
                Expanded(
                  child: isLoadingAddress
                      ? LinearProgressIndicator()
                      : Text(
                    address ?? 'Location not available',
                    style: TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: location == null
                ? Center(child: CircularProgressIndicator())
                : GoogleMap(
              onMapCreated: _onMapCreated,
              initialCameraPosition: CameraPosition(
                target: location!,
                zoom: 16,
              ),
              markers: {
                Marker(
                  markerId: MarkerId("blind"),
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
              myLocationEnabled: true,
              myLocationButtonEnabled: true,
            ),
          ),
        ],
      ),
    );
  }
}