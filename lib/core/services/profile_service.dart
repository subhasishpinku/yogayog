import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yogayog/core/network/api_client.dart';
import 'package:yogayog/core/network/api_endpoints.dart';

class ProfileService {
  ProfileService({Dio? dio}) : _dio = dio ?? ApiClient.dio;

  final Dio _dio;

  Future<void> updateProfile({
    required String name,
    required String address,
    required String pincode,
    required String city,
    required String state,
    XFile? file,
  }) async {
    try {
      final fields = <String, dynamic>{
        'name': name,
        'address': address,
        'pincode': pincode,
        'city': city,
        'state': state,
      };

      if (file != null) {
        fields['file'] = await MultipartFile.fromFile(
          file.path,
          filename: file.name,
        );
      }

      final response = await _dio.post(
        ApiEndpoints.updateProfile,
        data: FormData.fromMap(fields),
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = response.data;
      if (data is! Map || data['success'] != true) {
        throw ProfileException(
          data is Map
              ? data['message']?.toString() ?? 'Unable to update profile'
              : 'Invalid response from the server',
        );
      }
    } on DioException catch (error) {
      final data = error.response?.data;
      throw ProfileException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Network error while updating profile',
      );
    }
  }

  Future<LogoutResponse> logout() async {
    try {
      final response = await _dio.post(ApiEndpoints.authLogout);
      final data = response.data;
      if (data is! Map) {
        throw const ProfileException('Invalid response from the server');
      }

      final result = LogoutResponse.fromJson(Map<String, dynamic>.from(data));
      if (!result.success) {
        throw ProfileException(result.message);
      }
      return result;
    } on DioException catch (error) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        throw ProfileException(data['message'].toString());
      }
      throw ProfileException(error.message ?? 'Network error while logging out');
    }
  }
}

class LogoutResponse {
  const LogoutResponse({required this.success, required this.message});

  final bool success;
  final String message;

  factory LogoutResponse.fromJson(Map<String, dynamic> json) {
    return LogoutResponse(
      success: json['success'] == true,
      message: json['message']?.toString() ?? 'Logged out successfully',
    );
  }
}

class ProfileException implements Exception {
  const ProfileException(this.message);

  final String message;

  @override
  String toString() => message;
}
