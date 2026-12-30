import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yogayog/core/network/api_client.dart';
import 'package:yogayog/core/network/api_endpoints.dart';

class DisputesService {
  DisputesService({Dio? dio}) : _dio = dio ?? ApiClient.dio;
  final Dio _dio;

  Future<List<Map<String, dynamic>>> getIssues() async {
    try {
      final response = await _dio.get(ApiEndpoints.getIssues);
      final data = response.data;
      if (response.statusCode == null ||
          response.statusCode! >= 400 ||
          data is! Map ||
          data['success'] == false) {
        throw DisputesException(
          data is Map && data['message'] != null
              ? data['message'].toString()
              : 'Unable to load claims',
        );
      }

      final claims = data['data'];
      if (claims is! List) return const [];
      return claims
          .whereType<Map>()
          .map((claim) => Map<String, dynamic>.from(claim))
          .toList();
    } on DioException catch (error) {
      final data = error.response?.data;
      throw DisputesException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Unable to load claims',
      );
    }
  }

  Future<List<Map<String, dynamic>>> getTickets() async {
    try {
      final response = await _dio.get(ApiEndpoints.ticketList);
      final data = response.data;
      if (response.statusCode == null ||
          response.statusCode! >= 400 ||
          data is! Map ||
          data['success'] != true) {
        throw DisputesException(
          data is Map && data['message'] != null
              ? data['message'].toString()
              : 'Unable to load tickets',
        );
      }

      final tickets = data['data'];
      if (tickets is! List) return const [];
      return tickets
          .whereType<Map>()
          .map((ticket) => Map<String, dynamic>.from(ticket))
          .toList();
    } on DioException catch (error) {
      final data = error.response?.data;
      throw DisputesException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Unable to load tickets',
      );
    }
  }

  Future<Map<String, dynamic>> getTicketDetails(int ticketId) async {
    try {
      final response = await _dio.get(ApiEndpoints.ticketDetails(ticketId));
      final data = response.data;
      if (response.statusCode == null ||
          response.statusCode! >= 400 ||
          data is! Map ||
          data['success'] != true ||
          data['data'] is! Map) {
        throw DisputesException(
          data is Map && data['success'] != true && data['message'] != null
              ? data['message'].toString()
              : 'Unable to load ticket details',
        );
      }
      return Map<String, dynamic>.from(data['data'] as Map);
    } on DioException catch (error) {
      final data = error.response?.data;
      throw DisputesException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Unable to load ticket details',
      );
    }
  }

  Future<String> createTicket({
    required String claimType,
    required String remarks,
  }) async {
    try {
      final response = await _dio.post(
        ApiEndpoints.createTicket,
        data: FormData.fromMap({'claim_type': claimType, 'remarks': remarks}),
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = response.data;
      if (response.statusCode == null ||
          response.statusCode! >= 400 ||
          data is! Map ||
          data['success'] != true) {
        throw DisputesException(
          data is Map && data['message'] != null
              ? data['message'].toString()
              : 'Unable to create ticket',
        );
      }
      return data['message']?.toString() ?? 'Ticket submitted successfully';
    } on DioException catch (error) {
      final data = error.response?.data;
      throw DisputesException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Unable to create ticket',
      );
    }
  }

  Future<void> sendIssue({
    required int orderId,
    required String issue,
    required String description,
    required List<XFile> photos,
    XFile? video,
  }) async {
    try {
      final fields = <String, dynamic>{
        'order_id': orderId,
        'issue': issue,
        'description': description,
        'photos[]': [
          for (final photo in photos)
            await MultipartFile.fromFile(photo.path, filename: photo.name),
        ],
      };
      if (video != null) {
        fields['video'] = await MultipartFile.fromFile(
          video.path,
          filename: video.name,
        );
      }
      final response = await _dio.post(
        ApiEndpoints.sendIssue,
        data: FormData.fromMap(fields),
        options: Options(contentType: 'multipart/form-data'),
      );
      final data = response.data;
      if (response.statusCode == null || response.statusCode! >= 400 ||
          data is Map && data['success'] == false) {
        throw DisputesException(
          data is Map && data['message'] != null
              ? data['message'].toString()
              : 'Unable to submit claim',
        );
      }
    } on DioException catch (error) {
      final data = error.response?.data;
      throw DisputesException(
        data is Map && data['message'] != null
            ? data['message'].toString()
            : error.message ?? 'Unable to submit claim',
      );
    }
  }
}

class DisputesException implements Exception {
  const DisputesException(this.message);
  final String message;
  @override
  String toString() => message;
}
