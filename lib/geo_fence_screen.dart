import 'dart:async';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:audioplayers/audioplayers.dart';
import 'location_service.dart';
import 'theme/app_theme.dart';
import 'config/app_config.dart';

class GeoFenceScreen extends StatefulWidget {
  @override
  _GeoFenceScreenState createState() => _GeoFenceScreenState();
}

class _GeoFenceScreenState extends State<GeoFenceScreen> {
  GoogleMapController? _mapController;
  LatLng? _initialPosition;
  Position? _currentPosition;
  double? _distanceFromCenter;
  Circle? _geoFenceCircle;
  StreamSubscription<Position>? _locationSubscription;
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isAlarmPlaying = false;
  static const double _fenceRadiusMeters = 25;

  bool get _showMap => !kIsWeb || AppConfig.enableGoogleMapsOnWeb;

  @override
  void initState() {
    super.initState();
    _initializeGeoFence();
  }

  Future<void> _initializeGeoFence() async {
    bool hasPermission = await LocationService.checkPermission();
    if (!hasPermission) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Location permission required")),
      );
      return;
    }

    Position position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    _initialPosition = LatLng(position.latitude, position.longitude);
    _currentPosition = position;
    _distanceFromCenter = 0;

    _geoFenceCircle = Circle(
      circleId: const CircleId("geoFence"),
      center: _initialPosition!,
      radius: _fenceRadiusMeters,
      strokeWidth: 2,
      strokeColor: AppColors.sos,
      fillColor: AppColors.sos.withOpacity(0.15),
    );

    _locationSubscription = LocationService.liveLocation.listen((position) {
      _checkGeoFence(position);
    });

    if (mounted) setState(() {});
  }

  void _checkGeoFence(Position newPosition) async {
    if (_geoFenceCircle == null) return;

    final distance = Geolocator.distanceBetween(
      _geoFenceCircle!.center.latitude,
      _geoFenceCircle!.center.longitude,
      newPosition.latitude,
      newPosition.longitude,
    );

    if (mounted) {
      setState(() {
        _currentPosition = newPosition;
        _distanceFromCenter = distance;
      });
    }

    if (distance > _geoFenceCircle!.radius && !_isAlarmPlaying) {
      await _audioPlayer.play(AssetSource('alarm.mp3'));
      if (mounted) setState(() => _isAlarmPlaying = true);
    } else if (distance <= _geoFenceCircle!.radius && _isAlarmPlaying) {
      await _audioPlayer.stop();
      if (mounted) setState(() => _isAlarmPlaying = false);
    }
  }

  bool get _isInsideFence =>
      _distanceFromCenter != null && _distanceFromCenter! <= _fenceRadiusMeters;

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _audioPlayer.dispose();
    super.dispose();
  }

  Widget _buildWebStatusPanel() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _isInsideFence ? Icons.check_circle : Icons.error_outline,
                        color: _isInsideFence ? Colors.green : AppColors.sos,
                        size: 28,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _isInsideFence ? 'Inside safe zone' : 'Outside safe zone',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: _isInsideFence ? Colors.green.shade700 : AppColors.sos,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _statusRow('Safe zone radius', '${_fenceRadiusMeters.toInt()} meters'),
                  if (_currentPosition != null) ...[
                    _statusRow('Your latitude', _currentPosition!.latitude.toStringAsFixed(6)),
                    _statusRow('Your longitude', _currentPosition!.longitude.toStringAsFixed(6)),
                  ],
                  if (_distanceFromCenter != null)
                    _statusRow('Distance from center', '${_distanceFromCenter!.toStringAsFixed(1)} m'),
                  if (_isAlarmPlaying)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        children: [
                          const Icon(Icons.alarm_on, color: AppColors.sos),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Alarm is playing — return to safe zone',
                              style: TextStyle(color: AppColors.sos, fontWeight: FontWeight.w500),
                            ),
                          ),
                          TextButton(
                            onPressed: () => _audioPlayer.stop(),
                            child: const Text('Stop'),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.map_outlined, color: Colors.amber.shade900),
                      const SizedBox(width: 8),
                      Text(
                        'Map view on Chrome',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Geo-fencing is active (alarm + location). To show the map on Chrome, enable Maps JavaScript API in Google Cloud:',
                  ),
                  const SizedBox(height: 12),
                  const Text('1. Open Google Cloud Console → APIs & Services → Library'),
                  const Text('2. Search "Maps JavaScript API" → Enable'),
                  const Text('3. Set AppConfig.enableGoogleMapsOnWeb = true'),
                  const Text('4. Restart the app'),
                  const SizedBox(height: 8),
                  SelectableText(
                    'API key: ${AppConfig.googleMapsApiKey}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey.shade600)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Geo-Fencing"),
        actions: [
          if (_isAlarmPlaying)
            IconButton(
              tooltip: 'Stop alarm',
              icon: const Icon(Icons.alarm_off),
              onPressed: () => _audioPlayer.stop(),
            ),
        ],
      ),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: _isAlarmPlaying
                ? AppColors.sos.withOpacity(0.1)
                : AppColors.primary.withOpacity(0.08),
            child: Row(
              children: [
                Icon(
                  _isAlarmPlaying ? Icons.warning_amber_rounded : Icons.fence,
                  color: _isAlarmPlaying ? AppColors.sos : AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _isAlarmPlaying
                        ? "Outside safe zone — alarm active!"
                        : "Stay within the safe zone (${_fenceRadiusMeters.toInt()}m radius)",
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: _isAlarmPlaying ? AppColors.sos : AppColors.primaryDark,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _initialPosition == null
                ? const Center(child: CircularProgressIndicator())
                : _showMap
                    ? GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: _initialPosition!,
                          zoom: 17,
                        ),
                        circles: {_geoFenceCircle!},
                        myLocationEnabled: !kIsWeb,
                        myLocationButtonEnabled: !kIsWeb,
                        onMapCreated: (controller) => _mapController = controller,
                      )
                    : _buildWebStatusPanel(),
          ),
        ],
      ),
    );
  }
}
