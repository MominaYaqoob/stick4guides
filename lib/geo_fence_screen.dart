import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:audioplayers/audioplayers.dart';
import 'location_service.dart';

class GeoFenceScreen extends StatefulWidget {
  @override
  _GeoFenceScreenState createState() => _GeoFenceScreenState();
}

class _GeoFenceScreenState extends State<GeoFenceScreen> {
  late GoogleMapController _mapController;
  LatLng? _initialPosition;
  Circle? _geoFenceCircle;
  StreamSubscription<Position>? _locationSubscription;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isAlarmPlaying = false;

  @override
  void initState() {
    super.initState();
    _initializeGeoFence();
  }

  Future<void> _initializeGeoFence() async {
    bool hasPermission = await LocationService.checkPermission();
    if (!hasPermission) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Location permission required")));
      return;
    }

    Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high);
    _initialPosition = LatLng(position.latitude, position.longitude);

    // Define 50-meter radius circle
    _geoFenceCircle = Circle(
      circleId: CircleId("geoFence"),
      center: _initialPosition!,
      radius: 25,
      strokeWidth: 2,
      strokeColor: Colors.red,
      fillColor: Colors.red.withOpacity(0.15),
    );

    // Start monitoring location
    _locationSubscription = LocationService.liveLocation.listen((position) {
      _checkGeoFence(position);
    });

    setState(() {});
  }

  void _checkGeoFence(Position newPosition) async {
    if (_geoFenceCircle == null) return;

    double distance = Geolocator.distanceBetween(
      _geoFenceCircle!.center.latitude,
      _geoFenceCircle!.center.longitude,
      newPosition.latitude,
      newPosition.longitude,
    );

    // When outside the fence and alarm isn't playing
    if (distance > _geoFenceCircle!.radius && !_isAlarmPlaying) {
      await _audioPlayer.play(AssetSource('alarm.mp3'));
      setState(() => _isAlarmPlaying = true);
    }
    // When back inside the fence and alarm is playing
    else if (distance <= _geoFenceCircle!.radius && _isAlarmPlaying) {
      await _audioPlayer.stop();
      setState(() => _isAlarmPlaying = false);
    }
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Geo-Fencing"),
        actions: [
          IconButton(
            icon: Icon(_isAlarmPlaying ? Icons.alarm_on : Icons.alarm_off),
            onPressed: _isAlarmPlaying ? () => _audioPlayer.stop() : null,
          ),
        ],
      ),
      body: _initialPosition == null
          ? Center(child: CircularProgressIndicator())
          : GoogleMap(
        initialCameraPosition: CameraPosition(
          target: _initialPosition!,
          zoom: 17,
        ),
        circles: {_geoFenceCircle!},
        myLocationEnabled: true,
        onMapCreated: (controller) => _mapController = controller,
      ),
    );
  }
}