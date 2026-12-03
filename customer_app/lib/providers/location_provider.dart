import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/constants.dart';
import '../services/location_service.dart';

class NeighborhoodPreset {
  final String area;
  final String fullAddress;
  final double latitude;
  final double longitude;

  const NeighborhoodPreset({
    required this.area,
    required this.fullAddress,
    required this.latitude,
    required this.longitude,
  });
}

class LocationProvider extends ChangeNotifier {
  final LocationService _locationService = LocationService();

  double _latitude = AppConstants.defaultLatitude;
  double _longitude = AppConstants.defaultLongitude;
  String _currentArea = AppConstants.defaultArea;
  String _currentAddress = 'House 24-B, Block K, Gulberg III, Lahore';
  bool _isLoading = false;
  bool _isUsingGps = false;
  String? _errorMessage;

  double get latitude => _latitude;
  double get longitude => _longitude;
  String get currentArea => _currentArea;
  String get currentAddress => _currentAddress;
  bool get isLoading => _isLoading;
  bool get isUsingGps => _isUsingGps;
  String? get errorMessage => _errorMessage;

  static const List<NeighborhoodPreset> lahorePresets = [
    NeighborhoodPreset(
      area: 'Gulberg III, Lahore',
      fullAddress: 'House 24-B, Block K, Gulberg III, Lahore',
      latitude: 31.5204,
      longitude: 74.3587,
    ),
    NeighborhoodPreset(
      area: 'Model Town, Lahore',
      fullAddress: 'House 118, C-Block, Model Town, Lahore',
      latitude: 31.4832,
      longitude: 74.3248,
    ),
    NeighborhoodPreset(
      area: 'Johar Town, Lahore',
      fullAddress: 'Plot 42, Block G-1, Johar Town, Lahore',
      latitude: 31.4697,
      longitude: 74.2728,
    ),
    NeighborhoodPreset(
      area: 'DHA Phase 5, Lahore',
      fullAddress: 'Street 14, Sector K, DHA Phase 5, Lahore',
      latitude: 31.4622,
      longitude: 74.4077,
    ),
    NeighborhoodPreset(
      area: 'Garden Town, Lahore',
      fullAddress: 'House 9, Babar Block, New Garden Town, Lahore',
      latitude: 31.5015,
      longitude: 74.3210,
    ),
  ];

  Future<void> initializeLocation() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      final savedArea = prefs.getString(AppConstants.prefSavedAddress);
      final savedLat = prefs.getDouble(AppConstants.prefSavedLat);
      final savedLng = prefs.getDouble(AppConstants.prefSavedLng);

      if (savedArea != null && savedLat != null && savedLng != null) {
        _currentAddress = savedArea;
        _latitude = savedLat;
        _longitude = savedLng;
        _currentArea = savedArea.split(',').take(2).join(',').trim();
      } else {
        await refreshGpsLocation();
      }
    } catch (e) {
      _errorMessage = 'Could not restore location: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshGpsLocation() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final result = await _locationService.getCurrentLocation();
      _latitude = result.latitude;
      _longitude = result.longitude;
      _currentArea = result.area;
      _currentAddress = result.fullAddress;
      _isUsingGps = result.isFromGps;
      await _persistLocation();
    } catch (e) {
      _errorMessage = 'Unable to detect GPS location.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> setManualLocation({
    required String area,
    required String fullAddress,
    required double latitude,
    required double longitude,
  }) async {
    _currentArea = area;
    _currentAddress = fullAddress;
    _latitude = latitude;
    _longitude = longitude;
    _isUsingGps = false;
    await _persistLocation();
    notifyListeners();
  }

  double distanceTo(double targetLat, double targetLng) {
    return _locationService.calculateDistanceKm(
      _latitude,
      _longitude,
      targetLat,
      targetLng,
    );
  }

  Future<void> _persistLocation() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.prefSavedAddress, _currentAddress);
    await prefs.setDouble(AppConstants.prefSavedLat, _latitude);
    await prefs.setDouble(AppConstants.prefSavedLng, _longitude);
  }
}
