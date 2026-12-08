import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../../core/api/api_failure.dart';
import 'invoice_models.dart';

enum LocationFailureKind {
  serviceDisabled,
  denied,
  deniedForever,
  timeout,
  unavailable,
  invalid,
}

class LocationFailure implements Exception {
  const LocationFailure(this.kind);
  final LocationFailureKind kind;
}

abstract interface class InvoiceLocation {
  Future<GeoPoint> current();
}

class DeviceInvoiceLocation implements InvoiceLocation {
  @override
  Future<GeoPoint> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationFailure(LocationFailureKind.serviceDisabled);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationFailure(LocationFailureKind.deniedForever);
      }
      if (permission != LocationPermission.always &&
          permission != LocationPermission.whileInUse) {
        throw const LocationFailure(LocationFailureKind.denied);
      }
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final point = GeoPoint(position.latitude, position.longitude);
      if (!point.isValid) {
        throw const LocationFailure(LocationFailureKind.invalid);
      }
      return point;
    } on LocationFailure {
      rethrow;
    } on TimeoutException {
      throw const LocationFailure(LocationFailureKind.timeout);
    } on PermissionDeniedException {
      throw const LocationFailure(LocationFailureKind.denied);
    } on LocationServiceDisabledException {
      throw const LocationFailure(LocationFailureKind.serviceDisabled);
    } on ApiFailure {
      rethrow;
    } catch (_) {
      throw const LocationFailure(LocationFailureKind.unavailable);
    }
  }
}
