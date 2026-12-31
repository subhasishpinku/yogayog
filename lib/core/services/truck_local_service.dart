import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:yogayog/core/network/api_client.dart';
import 'package:yogayog/core/network/api_endpoints.dart';
import 'package:yogayog/core/services/pincodecheck_service.dart';

class TruckLocalService {
  TruckLocalService({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  Future<PincodeServiceability> checkPincode({required String pincode}) async {
    return PincodeCheckService(dio: _dio).checkPincode(pincode);
  }

  /// Prints data to the console in debug builds only.
  void _printData(String name, Object? data) {
    if (!kDebugMode) return;
    String text;
    try {
      text = const JsonEncoder.withIndent('  ').convert(data);
    } catch (_) {
      text = data.toString();
    }
    debugPrint('===== $name =====');
    text.split('\n').forEach(debugPrint);
    debugPrint('===== $name END =====');
  }

  Future<TruckRateResponse> getRates({required Map<String, dynamic> payload}) async {
    _printData('truck rates REQUEST', payload);
    try {
      final response = await _dio.post(ApiEndpoints.rates, data: payload);
      final data = response.data;
      _printData('truck rates RESPONSE ${response.statusCode}', data);
      if (data is! Map || data['success'] != true || data['rates'] is! List) {
        throw TruckLocalException(
          data is Map ? data['message']?.toString() ?? 'Unable to calculate truck rates' : 'Invalid response from the server',
        );
      }
      return TruckRateResponse.fromJson(Map<String, dynamic>.from(data));
    } on DioException catch (error) {
      final data = error.response?.data;
      _printData('truck rates ERROR', data ?? error.message);
      throw TruckLocalException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Network error while calculating truck rates',
      );
    }
  }
}

class TruckRateResponse {
  const TruckRateResponse({required this.serviceType, required this.distance, required this.rates});
  final String serviceType;
  final double distance;
  final List<TruckVehicleRate> rates;

  factory TruckRateResponse.fromJson(Map<String, dynamic> json) => TruckRateResponse(
        serviceType: json['service_type']?.toString() ?? '',
        distance: _truckDouble(json['distance']),
        rates: (json['rates'] as List).whereType<Map>().map((item) => TruckVehicleRate.fromJson(Map<String, dynamic>.from(item))).toList(),
      );
}

class TruckVehicleRate {
  const TruckVehicleRate({required this.vehicleType, this.vehicleWeight = 0, required this.basePrice, required this.price, required this.breakdown});
  final String vehicleType;
  final double vehicleWeight;
  final double basePrice;
  final double price;
  final TruckPriceBreakdown breakdown;

  factory TruckVehicleRate.fromJson(Map<String, dynamic> json) => TruckVehicleRate(
        vehicleType: json['vehicle_type']?.toString() ?? '',
        vehicleWeight: _truckDouble(json['vehicle_weight']),
        basePrice: _truckDouble(json['base_price']),
        price: _truckDouble(json['price']),
        breakdown: TruckPriceBreakdown.fromJson(json['price_breakdown'] is Map ? Map<String, dynamic>.from(json['price_breakdown']) : const {}),
      );
}

class TruckPriceBreakdown {
  const TruckPriceBreakdown({required this.basePrice, required this.otherCharges, required this.gstAmount, required this.finalPrice});
  final double basePrice;
  final double otherCharges;
  final double gstAmount;
  final double finalPrice;

  factory TruckPriceBreakdown.fromJson(Map<String, dynamic> json) => TruckPriceBreakdown(
        basePrice: _truckDouble(json['base_price']),
        otherCharges: _truckDouble(json['other_charges']),
        gstAmount: _truckDouble(json['gst_amount']),
        finalPrice: _truckDouble(json['final_price']),
      );
}

double _truckDouble(Object? value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;

class TruckLocalException implements Exception {
  const TruckLocalException(this.message);
  final String message;
  @override
  String toString() => message;
}
