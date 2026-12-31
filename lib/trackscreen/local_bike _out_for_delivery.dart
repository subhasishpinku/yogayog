import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:intl/intl.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/home_service.dart';
import 'package:url_launcher/url_launcher.dart';

class LocalBikeOutForDelivery extends StatefulWidget {
  const LocalBikeOutForDelivery({
    super.key,
    this.trackingNumber = '',
    this.serviceName = '',
    this.subServiceName = '',
    this.pickupName = '',
    this.pickupCity = '',
    this.pickupAddress = '',
    this.pickupMobile = '',
    this.dropName = '',
    this.dropCity = '',
    this.dropAddress = '',
    this.dropMobile = '',
    this.riderName = '',
    this.riderMobile = '',
    this.orderDate = '',
    this.amount = 0,
    this.status = 'Out for Delivery',
    this.paymentDone = false,
    this.paymentMode = 'WALLET',
  });

  final String trackingNumber;
  final String serviceName;
  final String subServiceName;
  final String pickupName;
  final String pickupCity;
  final String pickupAddress;
  final String pickupMobile;
  final String dropName;
  final String dropCity;
  final String dropAddress;
  final String dropMobile;
  final String riderName;
  final String riderMobile;
  final String orderDate;
  final double amount;
  final String status;
  final bool paymentDone;
  final String paymentMode;

  @override
  State<LocalBikeOutForDelivery> createState() =>
      _LocalBikeOutForDeliveryState();
}

class _LocalBikeOutForDeliveryState extends State<LocalBikeOutForDelivery> {
  static const navy = AppColors.primaryMain;
  static const green = Color(0xFF2DBE5B);
  static const yellow = Color(0xFFFFC400);
  static const page = Color(0xFFF4F4FA);

  gmaps.LatLng? _pickupLocation;
  gmaps.LatLng? _dropLocation;
  gmaps.GoogleMapController? _mapController;
  bool _isMapLoading = true;
  List<gmaps.LatLng> _routePoints = const [];
  String _routeDistance = '';
  String _routeDuration = '';
  TrackOrderData? _tracking;
  bool _isTrackingLoading = true;
  static const _googleMapsApiKey = 'AIzaSyC6atqg-XZ8SVzSlLrt5W5mhCgkG-8h6Lo';

  @override
  void initState() {
    super.initState();
    _logBooking();
    _loadMapLocations();
    _loadTracking();
  }

  /// Prints an API response to the console in debug builds only.
  void _logApi(String name, Object? response) {
    if (!kDebugMode) return;
    String text;
    try {
      text = const JsonEncoder.withIndent('  ').convert(response);
    } catch (_) {
      text = response.toString();
    }
    debugPrint('===== [LocalBike] $name =====');
    for (final line in text.split('\n')) {
      // Android cuts long console lines, so print them in parts.
      for (var start = 0; start < line.length; start += 800) {
        final end = start + 800 < line.length ? start + 800 : line.length;
        debugPrint(line.substring(start, end));
      }
    }
    debugPrint('===== [LocalBike] $name END =====');
  }

  void _logBooking() => _logApi('bookings (data passed to this page)', {
    'tracking_number': widget.trackingNumber,
    'service_name': widget.serviceName,
    'sub_service_name': widget.subServiceName,
    'status': widget.status,
    'order_date': widget.orderDate,
    'amount': widget.amount,
    'payment_done': widget.paymentDone,
    'payment_mode': widget.paymentMode,
    'pickup': {
      'name': widget.pickupName,
      'mobile': widget.pickupMobile,
      'city': widget.pickupCity,
      'address': widget.pickupAddress,
    },
    'drop': {
      'name': widget.dropName,
      'mobile': widget.dropMobile,
      'city': widget.dropCity,
      'address': widget.dropAddress,
    },
    'rider': {'name': widget.riderName, 'mobile': widget.riderMobile},
  });

  void _logTracking(TrackOrderData data) => _logApi('track-order', {
    'order_id': data.orderId,
    'customer_name': data.customerName,
    'weight': data.weight,
    'value': data.value,
    'status': data.status,
    'last_updated': data.lastUpdated,
    'timeline': [
      for (final event in data.timeline)
        {
          'status': event.status,
          'created_at': event.createdAt,
          'updated_at': event.updatedAt,
        },
    ],
  });

  Future<void> _loadTracking() async {
    TrackOrderData? tracking;
    if (widget.trackingNumber.isNotEmpty) {
      try {
        tracking = await HomeService().trackOrder(widget.trackingNumber);
        _logTracking(tracking);
      } catch (error) {
        _logApi('track-order ERROR', error.toString());
        // The page still shows the booking data it was opened with.
      }
    }
    if (!mounted) return;
    setState(() {
      _tracking = tracking;
      _isTrackingLoading = false;
    });
  }

  bool get _isDelivered => widget.status.trim().toLowerCase() == 'delivered';

  String get _weightText {
    final weight = _tracking?.weight;
    if (weight == null) return '—';
    final text = weight
        .toStringAsFixed(2)
        .replaceFirst(RegExp(r'\.?0+$'), '');
    return '$text kg';
  }

  String get _riderInitials {
    final parts = widget.riderName
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'R';
    final last = parts.length > 1 ? parts.last[0] : '';
    return '${parts.first[0]}$last'.toUpperCase();
  }

  Future<void> _loadMapLocations() async {
    final pickup = await _coordinatesFor(
      widget.pickupAddress.isNotEmpty
          ? widget.pickupAddress
          : widget.pickupCity,
    );
    final drop = await _coordinatesFor(
      widget.dropAddress.isNotEmpty ? widget.dropAddress : widget.dropCity,
    );
    final route = pickup != null && drop != null
        ? await _fetchRoute(pickup, drop)
        : const <gmaps.LatLng>[];

    if (!mounted) return;
    setState(() {
      _pickupLocation = pickup;
      _dropLocation = drop;
      _routePoints = route;
      _isMapLoading = false;
    });
    _fitMapToRoute();
  }

  Future<List<gmaps.LatLng>> _fetchRoute(
    gmaps.LatLng origin,
    gmaps.LatLng destination,
  ) async {
    try {
      final response = await Dio().get(
        'https://maps.googleapis.com/maps/api/directions/json',
        queryParameters: {
          'origin': '${origin.latitude},${origin.longitude}',
          'destination': '${destination.latitude},${destination.longitude}',
          'mode': 'driving',
          'key': _googleMapsApiKey,
        },
      );
      final data = response.data;
      _logApi('Google directions', data);
      final encoded =
          data is Map &&
              data['routes'] is List &&
              (data['routes'] as List).isNotEmpty
          ? ((data['routes'] as List).first['overview_polyline']?['points'])
          : null;
      if (encoded is! String || encoded.isEmpty) return const [];
      final legs = (data['routes'] as List).first['legs'];
      if (legs is List && legs.isNotEmpty) {
        _routeDistance = legs.first['distance']?['text']?.toString() ?? '';
        _routeDuration = legs.first['duration']?['text']?.toString() ?? '';
      }
      return _decodePolyline(encoded);
    } catch (error) {
      _logApi('Google directions ERROR', error.toString());
      return const [];
    }
  }

  List<gmaps.LatLng> _decodePolyline(String encoded) {
    final points = <gmaps.LatLng>[];
    var index = 0;
    var latitude = 0;
    var longitude = 0;

    while (index < encoded.length) {
      var shift = 0;
      var result = 0;
      int byte;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20 && index < encoded.length);
      latitude += (result & 1) != 0 ? ~(result >> 1) : result >> 1;

      shift = 0;
      result = 0;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20 && index < encoded.length);
      longitude += (result & 1) != 0 ? ~(result >> 1) : result >> 1;

      points.add(gmaps.LatLng(latitude / 1e5, longitude / 1e5));
    }
    return points;
  }

  Future<gmaps.LatLng?> _coordinatesFor(String address) async {
    if (address.trim().isEmpty) return null;
    try {
      final locations = await locationFromAddress(address);
      _logApi('Geocoding: $address', [
        for (final item in locations)
          {'lat': item.latitude, 'lng': item.longitude},
      ]);
      if (locations.isEmpty) return null;
      return gmaps.LatLng(locations.first.latitude, locations.first.longitude);
    } catch (error) {
      _logApi('Geocoding ERROR: $address', error.toString());
      return null;
    }
  }

  void _fitMapToRoute() {
    final controller = _mapController;
    final pickup = _pickupLocation;
    final drop = _dropLocation;
    if (controller == null || pickup == null || drop == null) return;

    final bounds = gmaps.LatLngBounds(
      southwest: gmaps.LatLng(
        pickup.latitude < drop.latitude ? pickup.latitude : drop.latitude,
        pickup.longitude < drop.longitude ? pickup.longitude : drop.longitude,
      ),
      northeast: gmaps.LatLng(
        pickup.latitude > drop.latitude ? pickup.latitude : drop.latitude,
        pickup.longitude > drop.longitude ? pickup.longitude : drop.longitude,
      ),
    );
    controller.animateCamera(gmaps.CameraUpdate.newLatLngBounds(bounds, 55));
  }
 static const black = AppColors.primaryMain;
  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: page,
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              _header(),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _mapPanel(),
                      _etaCard(),
                      _riderCard(),
                      _quickInfo(),
                      _sectionTitle('Shipment Details'),
                      _detailsCard(),
                      _sectionTitle('Status Updates'),
                      _timeline(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        8,
        7 + MediaQuery.paddingOf(context).top,
        8,
        22,
      ),
      color: navy,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Row(
              children: [
                Icon(Icons.arrow_back, color: Colors.white, size: 20),
                SizedBox(width: 4),
                Text(
                  'All Orders',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    height: .95,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.only(left: 6, top: 12),
            child: Text(
              widget.trackingNumber,
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  [
                    widget.serviceName,
                    widget.status,
                  ].where((text) => text.trim().isNotEmpty).join(' · '),
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (!_isDelivered)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F8EC),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.circle, color: green, size: 8),
                      SizedBox(width: 4),
                      Text(
                        'Live',
                        style: TextStyle(
                          color: green,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _mapPanel() {
    final pickup = _pickupLocation ?? const gmaps.LatLng(22.5726, 88.3639);
    final markers = <gmaps.Marker>{
      gmaps.Marker(
        markerId: const gmaps.MarkerId('pickup'),
        position: pickup,
        infoWindow: const gmaps.InfoWindow(title: 'Pickup'),
      ),
      if (_dropLocation != null)
        gmaps.Marker(
          markerId: const gmaps.MarkerId('drop'),
          position: _dropLocation!,
          icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
            gmaps.BitmapDescriptor.hueYellow,
          ),
          infoWindow: const gmaps.InfoWindow(title: 'Drop'),
        ),
    };
    final polylines = <gmaps.Polyline>{
      if (_routePoints.length > 1)
        gmaps.Polyline(
          polylineId: const gmaps.PolylineId('pickup_to_drop'),
          points: _routePoints,
          color: navy,
          width: 5,
        ),
    };

    return SizedBox(
      height: 180,
      child: Stack(
        children: [
          Positioned.fill(
            child: gmaps.GoogleMap(
              initialCameraPosition: gmaps.CameraPosition(
                target: pickup,
                zoom: 11,
              ),
              markers: markers,
              polylines: polylines,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              mapToolbarEnabled: false,
              compassEnabled: true,
              onMapCreated: (controller) {
                _mapController = controller;
                _fitMapToRoute();
              },
            ),
          ),
          if (_isMapLoading)
            const Positioned.fill(
              child: ColoredBox(
                color: Color(0xFFE7EBFA),
                child: Center(child: CircularProgressIndicator()),
              ),
            ),
          Positioned(
            left: 0,
            top: 12,
            child: _mapLabel(
              'Pickup to drop',
              _routeDistance.isEmpty ? '—' : _routeDistance,
            ),
          ),
          Positioned(
            right: 0,
            top: 12,
            child: InkWell(
              onTap: _openFullMap,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: yellow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                  '🗺️ Full Map',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openFullMap() async {
    final origin = widget.pickupAddress.isNotEmpty
        ? widget.pickupAddress
        : widget.pickupCity;
    final destination = widget.dropAddress.isNotEmpty
        ? widget.dropAddress
        : widget.dropCity;

    if (origin.isEmpty || destination.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pickup or drop address is unavailable.')),
      );
      return;
    }

    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'origin': origin,
      'destination': destination,
      'travelmode': 'driving',
    });

    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to open the map.')));
    }
  }

  Widget _mapLabel(String title, String value) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 5),
      decoration: BoxDecoration(
        color: const Color(0xFF555861),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(color: Colors.white70, fontSize: 10),
          ),
          Text(
            value,
            style: const TextStyle(
              color: yellow,
              fontSize: 15,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _etaCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F2FF),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Estimated Travel Time',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                ),
                const SizedBox(height: 3),
                Text(
                  _routeDuration.isEmpty ? '—' : _routeDuration,
                  style: const TextStyle(
                    color: green,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const Text('⚡', style: TextStyle(fontSize: 29)),
        ],
      ),
    );
  }

  Widget _riderCard() {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: _cardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: const Color(0xFFECEFFF),
            child: Text(
              _riderInitials,
              style: const TextStyle(color: navy, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${widget.riderName.isEmpty ? 'Rider' : widget.riderName} · 🛵',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                SizedBox(height: 3),
                Text(
                  widget.riderMobile.isEmpty
                      ? 'Rider contact unavailable'
                      : widget.riderMobile,
                  style: TextStyle(color: Colors.grey, fontSize: 12),
                ),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: _callRider,
            icon: const Icon(Icons.call, size: 16),
            label: const Text('Call'),
            style: ElevatedButton.styleFrom(
              backgroundColor: yellow,
              foregroundColor: Colors.black,
              elevation: 0,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _callRider() async {
    final phone = widget.riderMobile.replaceAll(RegExp(r'[^0-9+]'), '');
    if (phone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Rider phone number is unavailable.')),
      );
      return;
    }

    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the phone dialer.')),
      );
    }
  }

  Widget _quickInfo() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          _infoTile('📦', _weightText, 'Weight'),
          _infoTile(
            '🛵',
            widget.serviceName.isEmpty ? '—' : widget.serviceName,
            'Vehicle',
          ),
          _infoTile(
            '💵',
            widget.paymentDone
                ? 'Paid ₹${widget.amount}'
                : 'Due ₹${widget.amount}',
            'Payment',
          ),
          _infoTile('💳', widget.paymentMode, 'Payment Mode'),
        ],
      ),
    );
  }

  Widget _infoTile(String icon, String value, String label) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: _cardDecoration(),
        child: Column(
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 3),
            Text(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.grey, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 15, 4, 7),
    child: Text(
      title,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
    ),
  );

  Widget _detailsCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(15, 9, 15, 9),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          _detailRow(
            'From',
            '${widget.pickupName.isEmpty ? 'Pickup' : widget.pickupName}\n${widget.pickupAddress.isEmpty ? '—' : widget.pickupAddress}',
          ),
          _detailRow(
            'To',
            '${widget.dropName.isEmpty ? 'Drop' : widget.dropName}\n${widget.dropAddress.isEmpty ? '—' : widget.dropAddress}',
          ),
          _detailRow(
            'Service',
            widget.serviceName.isEmpty ? '—' : widget.serviceName,
          ),
          _detailRow(
            'Booked On',
            widget.orderDate.isEmpty ? '—' : widget.orderDate,
          ),
          _detailRow(
            'Payment',
            widget.paymentDone
                ? 'Paid · ₹${widget.amount}'
                : 'Payment pending · ₹${widget.amount}',
          ),
          _detailRow('Payment Mode', widget.paymentMode),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: 85,
            child: Text(
              label,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }

  Widget _timeline() {
    if (_isTrackingLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final events = [...?_tracking?.timeline]
      ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    if (events.isEmpty) {
      // No history from the API: show only the booking's current status.
      return _TimelineItem(
        widget.status,
        widget.orderDate.isEmpty ? '—' : 'Booked on ${widget.orderDate}',
        'Current status',
        _isDelivered ? Icons.check : Icons.circle,
        _isDelivered ? navy : yellow,
        last: true,
      );
    }

    return Column(
      children: [
        for (var index = 0; index < events.length; index++)
          _timelineEvent(events[index], last: index == events.length - 1),
      ],
    );
  }

  Widget _timelineEvent(TrackingTimeline event, {required bool last}) {
    final isCurrent = last && event.status.trim().toLowerCase() != 'delivered';
    final date = DateTime.tryParse(event.createdAt);
    return _TimelineItem(
      _statusLabel(event.status),
      date == null ? event.createdAt : DateFormat('d MMM yyyy').format(date),
      date == null ? '' : DateFormat('h:mm a').format(date),
      isCurrent ? Icons.circle : Icons.check,
      isCurrent ? yellow : navy,
      last: last,
    );
  }

  String _statusLabel(String status) => status
      .replaceAll('_', ' ')
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .map(
        (word) => '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
      )
      .join(' ');

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    boxShadow: const [
      BoxShadow(color: Color(0x10000000), blurRadius: 7, offset: Offset(0, 3)),
    ],
  );
}

class _TimelineItem extends StatelessWidget {
  const _TimelineItem(
    this.title,
    this.subtitle,
    this.time,
    this.icon,
    this.color, {
    this.last = false,
  });
  final String title, subtitle, time;
  final IconData icon;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: color,
                child: Icon(
                  icon,
                  size: 13,
                  color: color == const Color(0xFFFFC400)
                      ? Colors.black
                      : Colors.white,
                ),
              ),
              if (!last)
                Expanded(
                  child: Container(width: 2, color: const Color(0xFF202A8D)),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: color == const Color(0xFFFFC400)
                          ? const Color(0xFF202A8D)
                          : Colors.black,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                  Text(
                    time,
                    style: const TextStyle(color: Colors.grey, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFE7EBFA);
    canvas.drawRect(Offset.zero & size, bg);
    final grid = Paint()
      ..color = const Color(0x18002A80)
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 32)
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    for (double y = 0; y < size.height; y += 27)
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    final route = Paint()
      ..color = const Color(0xFF9BA9E0)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(65, 128)
      ..lineTo(200, 128)
      ..quadraticBezierTo(252, 128, 252, 78)
      ..lineTo(252, 58);
    canvas.drawPath(path, route);
    canvas.drawCircle(
      const Offset(65, 128),
      3,
      Paint()..color = const Color(0xFF202A8D),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
