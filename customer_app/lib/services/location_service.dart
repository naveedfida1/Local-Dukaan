import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

import '../config/constants.dart';

class LocationResult {
  final double latitude;
  final double longitude;
  final String area;
  final String fullAddress;
  final bool isFromGps;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.area,
    required this.fullAddress,
    this.isFromGps = false,
  });
}

class LocationService {
  Future<LocationResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          latitude: AppConstants.defaultLatitude,
          longitude: AppConstants.defaultLongitude,
          area: AppConstants.defaultArea,
          fullAddress: 'House 24-B, Block K, Gulberg III, Lahore',
          isFromGps: false,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return const LocationResult(
          latitude: AppConstants.defaultLatitude,
          longitude: AppConstants.defaultLongitude,
          area: AppConstants.defaultArea,
          fullAddress: 'House 24-B, Block K, Gulberg III, Lahore',
          isFromGps: false,
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final addressInfo = await reverseGeocode(
        position.latitude,
        position.longitude,
      );

      return LocationResult(
        latitude: position.latitude,
        longitude: position.longitude,
        area: addressInfo.area,
        fullAddress: addressInfo.fullAddress,
        isFromGps: true,
      );
    } catch (e) {
      debugPrint('Location lookup fallback: $e');
      return const LocationResult(
        latitude: AppConstants.defaultLatitude,
        longitude: AppConstants.defaultLongitude,
        area: AppConstants.defaultArea,
        fullAddress: 'House 24-B, Block K, Gulberg III, Lahore',
        isFromGps: false,
      );
    }
  }

  Future<LocationResult> reverseGeocode(double lat, double lng) async {
    try {
      final geocoding = Geocoding();
      final placemarks = await geocoding.placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final areaParts = [
          p.subLocality,
          p.locality,
        ].where((e) => e != null && e.trim().isNotEmpty).cast<String>().toList();

        final fullParts = [
          p.street,
          p.subLocality,
          p.locality,
          p.administrativeArea,
        ].where((e) => e != null && e.trim().isNotEmpty).cast<String>().toList();

        final area =
            areaParts.isNotEmpty ? areaParts.join(', ') : AppConstants.defaultArea;
        final full = fullParts.isNotEmpty ? fullParts.join(', ') : area;

        return LocationResult(
          latitude: lat,
          longitude: lng,
          area: area,
          fullAddress: full,
          isFromGps: true,
        );
      }
    } catch (e) {
      debugPrint('Reverse geocoding failed: $e');
    }

    return LocationResult(
      latitude: lat,
      longitude: lng,
      area: AppConstants.defaultArea,
      fullAddress: 'Gulberg III, Lahore',
      isFromGps: false,
    );
  }

  double calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) *
            cos(_degToRad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return double.parse((earthRadiusKm * c).toStringAsFixed(1));
  }

  double _degToRad(double deg) => deg * (pi / 180.0);
}
