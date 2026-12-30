import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:yogayog/core/services/disputes_service.dart';
import 'package:yogayog/core/services/home_service.dart';

class DisputesProvider extends ChangeNotifier {
  DisputesProvider({DisputesService? service, HomeService? homeService})
    : _service = service ?? DisputesService(),
      _homeService = homeService ?? HomeService();
  final DisputesService _service;
  final HomeService _homeService;
  bool _isSubmitting = false;
  String? _errorMessage;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;

  Future<TrackOrderData?> trackOrder(String trackingNumber) async {
    final value = trackingNumber.trim();
    if (value.isEmpty) return null;

    _errorMessage = null;
    try {
      return await _homeService.trackOrder(value);
    } on HomeException catch (error) {
      _errorMessage = error.message;
      return null;
    }
  }

  Future<List<DisputeIssue>> getIssues() async {
    _errorMessage = null;
    try {
      final claims = await _service.getIssues();
      return claims.map(DisputeIssue.fromJson).toList();
    } on DisputesException catch (error) {
      _errorMessage = error.message;
      return const [];
    }
  }

  Future<List<DisputeIssue>> getTickets() async {
    _errorMessage = null;
    try {
      final tickets = await _service.getTickets();
      return tickets.map(DisputeIssue.fromJson).toList();
    } on DisputesException catch (error) {
      _errorMessage = error.message;
      return const [];
    }
  }

  Future<DisputeIssue?> getTicketDetails(int ticketId) async {
    _errorMessage = null;
    try {
      return DisputeIssue.fromJson(await _service.getTicketDetails(ticketId));
    } on DisputesException catch (error) {
      _errorMessage = error.message;
      return null;
    }
  }

  /// Returns the server's success message, or null when the ticket failed.
  Future<String?> createTicket({
    required String claimType,
    required String remarks,
  }) async {
    if (_isSubmitting) return null;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      return await _service.createTicket(
        claimType: claimType,
        remarks: remarks,
      );
    } on DisputesException catch (error) {
      _errorMessage = error.message;
      return null;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<bool> submitIssue({required int orderId, required String issue, required String description, required List<XFile> photos, XFile? video}) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();
    try {
      await _service.sendIssue(orderId: orderId, issue: issue, description: description, photos: photos, video: video);
      return true;
    } on DisputesException catch (error) {
      _errorMessage = error.message;
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }
}

class DisputeIssue {
  const DisputeIssue({
    required this.claimId,
    required this.claimType,
    required this.orderId,
    required this.status,
    required this.remarks,
    required this.createdAt,
    this.picture = '',
    this.ticketId,
    this.updatedAt = '',
  });

  factory DisputeIssue.fromJson(Map<String, dynamic> json) {
    return DisputeIssue(
      claimId: json['claim_id']?.toString() ?? '',
      claimType: json['claim_type']?.toString() ?? '',
      orderId: json['order_id']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      remarks: json['remarks']?.toString() ?? '',
      createdAt: json['created_at']?.toString() ?? '',
      picture: json['picture']?.toString() ?? '',
      ticketId: int.tryParse(json['ticket_id']?.toString() ?? ''),
      updatedAt: json['updated_at']?.toString() ?? '',
    );
  }

  final String claimId;
  final String claimType;
  final String orderId;
  final String status;
  final String remarks;
  final String createdAt;
  final String picture;

  /// Set only for support tickets; order claims have no ticket id.
  final int? ticketId;
  final String updatedAt;
}
