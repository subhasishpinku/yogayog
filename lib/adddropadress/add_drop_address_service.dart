import 'package:dio/dio.dart';
import 'package:yogayog/core/network/api_client.dart';
import 'package:yogayog/core/network/api_endpoints.dart';

class AddDropAddressService {
  AddDropAddressService({Dio? dio}) : _dio = dio ?? ApiClient.dio;

  final Dio _dio;

  static const _googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyC6atqg-XZ8SVzSlLrt5W5mhCgkG-8h6Lo',
  );

  /// Returns the city, district, state and areas of an Indian PIN code, or
  /// null when the PIN code is not found.
  Future<PincodeAddress?> getPincodeAddress(String pincode) async {
    // A separate Dio keeps the user's auth token out of the Google request.
    final response = await Dio().get(
      'https://maps.googleapis.com/maps/api/geocode/json',
      queryParameters: {
        'address': '$pincode, India',
        'components': 'country:IN|postal_code:$pincode',
        'key': _googleMapsApiKey,
      },
    );
    final data = response.data;
    if (data is! Map ||
        data['status'] != 'OK' && data['status'] != 'ZERO_RESULTS') {
      throw const AddDropAddressException('Unable to load address for this PIN');
    }
    final results = data['results'];
    if (results is! List || results.isEmpty || results.first is! Map) {
      return null;
    }
    final result = PincodeAddress.fromJson(
      Map<String, dynamic>.from(results.first as Map),
    );
    return result.pincode == pincode ? result : null;
  }

  Future<void> addPickupAddress({required Map<String, dynamic> payload}) async {
    try {
      final response = await _dio.post(ApiEndpoints.pickupLocation, data: payload);
      final data = response.data;
      if (data is Map && data['success'] == false) {
        throw AddDropAddressException(data['message']?.toString() ?? 'Unable to save address');
      }
    } on DioException catch (error) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        throw AddDropAddressException(data['message'].toString());
      }
      throw AddDropAddressException(error.message ?? 'Network error while saving address');
    }
  }
}

class PincodeAddress {
  const PincodeAddress({
    required this.pincode,
    required this.city,
    required this.district,
    required this.state,
    required this.areas,
    this.latitude,
    this.longitude,
  });

  final String pincode;
  final String city;
  final String district;
  final String state;
  final List<String> areas;
  final double? latitude;
  final double? longitude;

  factory PincodeAddress.fromJson(Map<String, dynamic> json) {
    String component(String type) {
      final components = json['address_components'];
      if (components is! List) return '';
      for (final item in components.whereType<Map>()) {
        final types = item['types'];
        if (types is List && types.contains(type)) {
          return item['long_name']?.toString() ?? '';
        }
      }
      return '';
    }

    // Google returns the district as level 3 and the division as level 2.
    final level3 = component('administrative_area_level_3');
    final district = level3.isNotEmpty
        ? level3
        : component('administrative_area_level_2');
    final locality = component('locality');
    final areas = json['postcode_localities'];
    final geometry = json['geometry'];
    final location = geometry is Map ? geometry['location'] : null;
    double? coordinate(String key) => location is Map
        ? double.tryParse(location[key]?.toString() ?? '')
        : null;

    return PincodeAddress(
      pincode: component('postal_code').replaceAll(' ', ''),
      city: locality.isNotEmpty ? locality : district,
      district: district,
      state: component('administrative_area_level_1'),
      areas: areas is List
          ? areas.map((area) => area.toString()).toList()
          : const [],
      latitude: coordinate('lat'),
      longitude: coordinate('lng'),
    );
  }
}

class AddDropAddressException implements Exception {
  const AddDropAddressException(this.message);
  final String message;
  @override
  String toString() => message;
}
