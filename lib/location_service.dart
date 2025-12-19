import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:geocoding/geocoding.dart';

class LocationService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final _addressCache = <String, String>{};

  static Stream<Position> get liveLocation => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.bestForNavigation,
      distanceFilter: 10,
    ),
  );

  static Future<bool> checkPermission() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return false;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return false;
    }

    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  }

  static Future<Map<String, dynamic>> getAddressFromCoordinates(double lat, double lng) async {
    try {
      String cacheKey = '${lat}_${lng}';
      if (_addressCache.containsKey(cacheKey)) {
        return {'fullAddress': _addressCache[cacheKey]!};
      }

      List<Placemark> placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks.first;
        String fullAddress = [
          place.street,
          place.subLocality,
          place.locality,
          place.postalCode,
          place.country
        ].where((part) => part != null && part.isNotEmpty).join(', ');

        _addressCache[cacheKey] = fullAddress;
        return {
          'street': place.street ?? '',
          'locality': place.locality ?? '',
          'postalCode': place.postalCode ?? '',
          'country': place.country ?? '',
          'fullAddress': fullAddress,
        };
      }
      return {'error': 'No address found'};
    } catch (e) {
      return {'error': 'Failed to get address: $e'};
    }
  }

  static Future<void> shareLocation() async {
    try {
      Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high);

      Map<String, dynamic> address = await getAddressFromCoordinates(
          position.latitude, position.longitude);

      String userId = _auth.currentUser!.uid;

      final friendsSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('friends')
          .get();

      if (friendsSnapshot.docs.isEmpty) {
        Get.snackbar("Error", "No friends found to share location");
        return;
      }

      for (var doc in friendsSnapshot.docs) {
        String friendId = doc.id;
        await _firestore
            .collection('users')
            .doc(friendId)
            .collection('shared_locations')
            .doc(userId)
            .set({
          'latitude': position.latitude,
          'longitude': position.longitude,
          'timestamp': Timestamp.now(),
          'address': address['fullAddress'],
          'street': address['street'],
        });
      }

      Get.snackbar("Success", "Location shared with address details");
    } catch (e) {
      Get.snackbar("Error", "Failed to share location: $e");
    }
  }

  static Future<void> startSharing() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print("User not authenticated");
        return;
      }

      final friendsSnapshot = await _firestore
          .collection('friends')
          .where('users', arrayContains: user.uid)
          .get();

      List<String> sharedWith = [];
      for (var doc in friendsSnapshot.docs) {
        List<dynamic> users = doc['users'];
        String friendId = users.firstWhere((id) => id != user.uid);
        sharedWith.add(friendId);
      }

      liveLocation.listen((position) async {
        Map<String, dynamic> address = await getAddressFromCoordinates(
            position.latitude, position.longitude);

        await _firestore.collection('live_locations').doc(user.uid).set({
          'latitude': position.latitude,
          'longitude': position.longitude,
          'timestamp': Timestamp.now(),
          'shared_with': sharedWith,
          'address': address['fullAddress'],
          'street': address['street'],
        });
      });

      Get.snackbar("Success", "Location sharing started!");
    } catch (e) {
      print("Location sharing error: $e");
      Get.snackbar("Error", "Failed to start sharing: ${e.toString()}");
    }
  }

  static Future<void> stopSharing() async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _firestore.collection('live_locations').doc(user.uid).delete();
  }
}