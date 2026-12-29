import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:yogayog/choosecourier/choose_courier.dart';
import 'package:yogayog/bikescreen/provider/bikescreen_provider.dart';
import 'package:yogayog/core/services/bikescreen_service.dart';
import 'package:yogayog/core/services/home_service.dart';
import 'package:yogayog/nationaldetails/provider/national_provider.dart';
import 'package:yogayog/core/services/national_service.dart';
import 'package:provider/provider.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/nationaldetails/national_details_next.dart';
import 'package:yogayog/nationaldetails/shipment_details.dart';

class _PlaceSuggestion {
  const _PlaceSuggestion({required this.placeId, required this.description});
  final String placeId;
  final String description;
}

class _GeoLocation {
  const _GeoLocation({
    required this.address,
    this.houseNumber = '',
    required this.city,
    required this.pincode,
    required this.state,
    this.latitude,
    this.longitude,
    this.clear = false,
  });
  final String address;
  final String houseNumber;
  final String city;
  final String pincode;
  final String state;
  final double? latitude;
  final double? longitude;
  final bool clear;
}

String _houseNumberFromAddress(String address) {
  final firstPart = address.split(',').first.trim();
  final match = RegExp(
    r'^(?:house\s*no\.?|h\.?\s*no\.?|flat|plot|#)?\s*([A-Za-z]?\d+[A-Za-z]?(?:[-/]\w+)?)',
    caseSensitive: false,
  ).firstMatch(firstPart);
  return match?.group(1) ?? '';
}

class _PlaceSearchDialog extends StatefulWidget {
  const _PlaceSearchDialog({
    this.title = 'Choose Pickup Location',
    required this.searchPlaces,
    required this.getPlaceDetails,
  });

  final Future<List<_PlaceSuggestion>> Function(String) searchPlaces;
  final Future<_GeoLocation> Function(String) getPlaceDetails;
  final String title;

  @override
  State<_PlaceSearchDialog> createState() => _PlaceSearchDialogState();
}

class _PlaceSearchDialogState extends State<_PlaceSearchDialog> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  List<_PlaceSuggestion> _suggestions = [];
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() {
        _suggestions = [];
        _error = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _loading = true);
      try {
        final suggestions = await widget.searchPlaces(value);
        if (!mounted) return;
        setState(() {
          _suggestions = suggestions;
          _error = null;
          _loading = false;
        });
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _error = error.toString().replaceFirst('Exception: ', '');
          _loading = false;
        });
      }
    });
  }

  Future<void> _selectPlace(_PlaceSuggestion suggestion) async {
    setState(() => _loading = true);
    try {
      final location = await widget.getPlaceDetails(suggestion.placeId);
      if (mounted) Navigator.pop(context, location);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.45,
        ),
        child: SingleChildScrollView(
          child: SizedBox(
            width: double.maxFinite,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _searchController,
                  autofocus: true,
                  onChanged: _onSearchChanged,
                  decoration: const InputDecoration(
                    hintText: 'Search address, city or pincode',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                if (_loading) const LinearProgressIndicator(),
                if (_error != null)
                  Text(_error!, style: const TextStyle(color: Colors.red)),
                if (_suggestions.isNotEmpty)
                  Column(
                    children: _suggestions.take(4).map((suggestion) {
                      return ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(suggestion.description),
                        onTap: () => _selectPlace(suggestion),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _PickupEditDialog extends StatefulWidget {
  const _PickupEditDialog({
    this.title = 'Edit Pickup Location',
    required this.initialAddress,
    this.initialHouseNumber = '',
    required this.initialCity,
    required this.initialPincode,
    required this.initialState,
    required this.initialLatitude,
    required this.initialLongitude,
    required this.searchPlaces,
    required this.getPlaceDetails,
    required this.getPincodeLocation,
    this.nameController,
    this.phoneController,
  });

  final String title;
  final String initialAddress;
  final String initialHouseNumber;
  final String initialCity;
  final String initialPincode;
  final String initialState;
  final double? initialLatitude;
  final double? initialLongitude;
  final Future<List<_PlaceSuggestion>> Function(String) searchPlaces;
  final Future<_GeoLocation> Function(String) getPlaceDetails;
  final Future<_GeoLocation> Function(String) getPincodeLocation;
  final TextEditingController? nameController;
  final TextEditingController? phoneController;

  @override
  State<_PickupEditDialog> createState() => _PickupEditDialogState();
}

class _PickupEditDialogState extends State<_PickupEditDialog> {
  late final TextEditingController _addressController;
  late final TextEditingController _houseNumberController;
  late final TextEditingController _cityController;
  late final TextEditingController _pincodeController;
  late final TextEditingController _stateController;
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  Timer? _debounce;
  List<_PlaceSuggestion> _suggestions = [];
  String? _error;
  double? _latitude;
  double? _longitude;
  bool _pincodeLoading = false;

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: widget.initialAddress);
    _houseNumberController = TextEditingController(
      text: widget.initialHouseNumber,
    );
    _cityController = TextEditingController(text: widget.initialCity);
    _pincodeController = TextEditingController(text: widget.initialPincode);
    _stateController = TextEditingController(text: widget.initialState);
    _latitude = widget.initialLatitude;
    _longitude = widget.initialLongitude;
    _latitudeController = TextEditingController(
      text: _latitude?.toString() ?? '',
    );
    _longitudeController = TextEditingController(
      text: _longitude?.toString() ?? '',
    );
    _nameController = widget.nameController ?? TextEditingController();
    _phoneController = widget.phoneController ?? TextEditingController();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _addressController.dispose();
    _houseNumberController.dispose();
    _cityController.dispose();
    _pincodeController.dispose();
    _stateController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    if (widget.nameController == null) _nameController.dispose();
    if (widget.phoneController == null) _phoneController.dispose();
    super.dispose();
  }

  void _searchAddress(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      try {
        final result = await widget.searchPlaces(value);
        if (!mounted) return;
        setState(() {
          _suggestions = result;
          _error = null;
        });
      } catch (error) {
        if (!mounted) return;
        setState(
          () => _error = error.toString().replaceFirst('Exception: ', ''),
        );
      }
    });
  }

  Future<void> _selectAddress(_PlaceSuggestion suggestion) async {
    try {
      final location = await widget.getPlaceDetails(suggestion.placeId);
      if (!mounted) return;
      setState(() {
        _addressController.text = location.address;
        _houseNumberController.text = _houseNumberFromAddress(location.address);
        _cityController.text = location.city;
        _pincodeController.text = location.pincode;
        _stateController.text = location.state;
        _latitude = location.latitude;
        _longitude = location.longitude;
        _latitudeController.text = _latitude?.toString() ?? '';
        _longitudeController.text = _longitude?.toString() ?? '';
        _suggestions = [];
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _onPincodeChanged(String value) async {
    if (!RegExp(r'^\d{6}$').hasMatch(value.trim())) return;
    setState(() {
      _pincodeLoading = true;
      _error = null;
    });
    try {
      final location = await widget.getPincodeLocation(value.trim());
      if (!mounted) return;
      setState(() {
        _addressController.text = location.address;
        _houseNumberController.text = _houseNumberFromAddress(location.address);
        _cityController.text = location.city;
        _stateController.text = location.state;
        _latitude = location.latitude;
        _longitude = location.longitude;
        _latitudeController.text = _latitude?.toString() ?? '';
        _longitudeController.text = _longitude?.toString() ?? '';
        _pincodeLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _addressController.clear();
        _houseNumberController.clear();
        _cityController.clear();
        _stateController.clear();
        _latitude = null;
        _longitude = null;
        _latitudeController.clear();
        _longitudeController.clear();
        _error = error.toString().replaceFirst('Exception: ', '');
        _pincodeLoading = false;
      });
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? type,
    ValueChanged<String>? onChanged,
    bool readOnly = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: type,
        onChanged: onChanged,
        readOnly: readOnly,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _field(_addressController, 'Address', onChanged: _searchAddress),
            _field(_houseNumberController, 'House Number'),
            if (widget.nameController != null) ...[
              _field(
                _nameController,
                widget.title == 'Edit Drop Location'
                    ? 'Drop Name'
                    : 'Pickup Name',
              ),
              _field(
                _phoneController,
                widget.title == 'Edit Drop Location'
                    ? 'Drop Phone'
                    : 'Pickup Phone',
                type: TextInputType.phone,
              ),
            ],
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            if (_suggestions.isNotEmpty)
              Column(
                children: _suggestions.take(4).map((suggestion) {
                  return ListTile(
                    dense: true,
                    leading: const Icon(Icons.location_on_outlined),
                    title: Text(suggestion.description),
                    onTap: () => _selectAddress(suggestion),
                  );
                }).toList(),
              ),
            _field(_cityController, 'City'),
            _field(
              _pincodeController,
              widget.title == 'Edit Drop Location' ? 'Drop PIN' : 'Pickup PIN',
              type: TextInputType.number,
              onChanged: _onPincodeChanged,
            ),
            if (_pincodeLoading) const LinearProgressIndicator(),
            _field(_stateController, 'State'),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(
            context,
            const _GeoLocation(
              address: '',
              city: '',
              pincode: '',
              state: '',
              latitude: null,
              longitude: null,
              clear: true,
            ),
          ),
          child: const Text('Clear'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(
            context,
            _GeoLocation(
              address: _addressController.text.trim(),
              houseNumber: _houseNumberController.text.trim(),
              city: _cityController.text.trim(),
              pincode: _pincodeController.text.trim(),
              state: _stateController.text.trim(),
              latitude: _latitude,
              longitude: _longitude,
            ),
          ),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class PackageBox {
  final lengthController = TextEditingController();
  final breadthController = TextEditingController();
  final heightController = TextEditingController();

  double get volumetricWeight {
    final length = double.tryParse(lengthController.text) ?? 0;
    final breadth = double.tryParse(breadthController.text) ?? 0;
    final height = double.tryParse(heightController.text) ?? 0;
    return (length * breadth * height) / 5000;
  }

  void dispose() {
    lengthController.dispose();
    breadthController.dispose();
    heightController.dispose();
  }
}

/// Disposes [controllers] only when the bottom sheet has left the widget tree.
/// `showModalBottomSheet` completes before the closing animation ends, so
/// disposing right after awaiting it breaks the text fields still on screen.
class _SheetControllersDisposer extends StatefulWidget {
  const _SheetControllersDisposer({
    required this.controllers,
    required this.child,
  });

  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<_SheetControllersDisposer> createState() =>
      _SheetControllersDisposerState();
}

class _SheetControllersDisposerState extends State<_SheetControllersDisposer> {
  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class NationalDetails extends StatefulWidget {
  const NationalDetails({super.key});

  @override
  State<NationalDetails> createState() => _NationalDetailsState();
}

class _NationalDetailsState extends State<NationalDetails> {
  bool _showLegacyPackageSection = false;
  bool _showInlineShipmentFields = false;
  final ValueNotifier<int> _packageBoxesVersion = ValueNotifier(0);
  static const placesKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyC6atqg-XZ8SVzSlLrt5W5mhCgkG-8h6Lo',
  );

  String selectedPackageType = 'Document';
  String selectedPackageSize = '0 - 500g';
  String selectedService = 'Express';

  final receiverNameController = TextEditingController();
  final mobileController = TextEditingController();
  final pickupNameController = TextEditingController();
  final pickupPhoneController = TextEditingController();
  final pickupPinController = TextEditingController();
  final addressController = TextEditingController();
  final houseNumberController = TextEditingController();
  final cityController = TextEditingController();
  final pinController = TextEditingController();
  final piecesController = TextEditingController(text: '1');
  final approximateWeightController = TextEditingController(text: '0.5');

  final List<PackageBox> packageBoxes = [];

  String pickupAddress = 'Fetching current location...';
  String pickupHouseNumber = '';
  final pickupHouseNumberController = TextEditingController();
  String pickupCity = '';
  String pickupPincode = '';
  String? pickupPincodeError;
  String pickupState = '';
  double? pickupLatitude;
  double? pickupLongitude;

  String dropAddress = 'Tap to add destination';
  String dropHouseNumber = '';
  String dropCity = '';
  String dropPincode = '';
  String? dropPincodeError;
  String dropState = '';
  double? dropLatitude;
  double? dropLongitude;
  gmaps.GoogleMapController? _locationMapController;
  List<gmaps.LatLng> _routePoints = [];
  String? _routeKey;
  static const Color blue = AppColors.primaryMain;
  static const Color yellow = AppColors.primaryButton;
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _loadSavedProfileContact();
    _loadCurrentPickupLocation();
  }

  Future<void> _loadSavedProfileContact() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      if (pickupNameController.text.trim().isEmpty) {
        pickupNameController.text =
            preferences.getString(HomeService.profileNameKey) ?? '';
      }
      if (pickupPhoneController.text.trim().isEmpty) {
        pickupPhoneController.text =
            preferences.getString(HomeService.profileMobileKey) ?? '';
      }
    });
  }

  @override
  void dispose() {
    receiverNameController.dispose();
    mobileController.dispose();
    pickupNameController.dispose();
    pickupPhoneController.dispose();
    pickupPinController.dispose();
    addressController.dispose();
    pickupHouseNumberController.dispose();
    houseNumberController.dispose();
    cityController.dispose();
    pinController.dispose();
    piecesController.dispose();
    approximateWeightController.dispose();
    _packageBoxesVersion.dispose();
    for (final box in packageBoxes) {
      box.dispose();
    }
    super.dispose();
  }

  // ==================== Google Places API ====================

  Future<List<_PlaceSuggestion>> _searchPlaces(String query) async {
    if (query.trim().length < 2 || placesKey.isEmpty) return [];
    final response = await Dio().get(
      'https://maps.googleapis.com/maps/api/place/autocomplete/json',
      queryParameters: {
        'input': query.trim(),
        'key': placesKey,
        'components': 'country:in',
      },
    );
    final data = response.data;
    if (data is! Map ||
        data['status'] != 'OK' && data['status'] != 'ZERO_RESULTS') {
      throw Exception('Places search failed');
    }
    final predictions = data['predictions'];
    return predictions is List
        ? predictions
              .whereType<Map>()
              .map(
                (item) => _PlaceSuggestion(
                  placeId: item['place_id']?.toString() ?? '',
                  description: item['description']?.toString() ?? '',
                ),
              )
              .toList()
        : [];
  }

  Future<_GeoLocation> _getPlaceDetails(String placeId) async {
    final response = await Dio().get(
      'https://maps.googleapis.com/maps/api/place/details/json',
      queryParameters: {
        'place_id': placeId,
        'fields': 'formatted_address,address_component,geometry',
        'key': placesKey,
      },
    );
    final data = response.data;
    final result = data is Map ? data['result'] : null;
    if (data is! Map || data['status'] != 'OK' || result is! Map) {
      throw Exception('Unable to load place');
    }
    String component(String type) {
      final components = result['address_components'];
      if (components is! List) return '';
      for (final item in components.whereType<Map>()) {
        final types = item['types'];
        if (types is List && types.contains(type))
          return item['long_name']?.toString() ?? '';
      }
      return '';
    }

    final geometry = result['geometry'];
    final location = geometry is Map ? geometry['location'] : null;
    double? coordinate(Object? value) {
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '');
    }

    return _GeoLocation(
      address: result['formatted_address']?.toString() ?? '',
      houseNumber: component('street_number'),
      city: component('locality').isNotEmpty
          ? component('locality')
          : component('administrative_area_level_2'),
      pincode: component('postal_code'),
      state: component('administrative_area_level_1'),
      latitude: location is Map ? coordinate(location['lat']) : null,
      longitude: location is Map ? coordinate(location['lng']) : null,
    );
  }

  Future<void> _loadAddressFromPincode(
    String value, {
    required bool pickup,
  }) async {
    final pincode = value.trim();
    if (mounted) {
      setState(() {
        if (pickup) {
          pickupPincode = pincode;
          pickupPincodeError = null;
          if (pincode.isEmpty) {
            pickupAddress = 'Tap to add pickup location';
            pickupCity = '';
            pickupState = '';
            pickupLatitude = null;
            pickupLongitude = null;
          }
        } else {
          dropPincode = pincode;
          dropPincodeError = null;
          if (pincode.isEmpty) {
            dropAddress = 'Tap to add destination';
            dropCity = '';
            dropState = '';
            dropLatitude = null;
            dropLongitude = null;
          }
        }
      });
    }
    if (!RegExp(r'^\d{6}$').hasMatch(pincode)) return;
    if (placesKey.isEmpty) {
      _setPincodeError(pickup, 'Google Maps API key is not configured');
      return;
    }

    try {
      final response = await Dio().get(
        'https://maps.googleapis.com/maps/api/geocode/json',
        queryParameters: {
          'address': '$pincode, India',
          'components': 'postal_code:$pincode|country:IN',
          'key': placesKey,
        },
      );
      final data = response.data;
      final results = data is Map ? data['results'] : null;
      if (data is! Map ||
          data['status'] != 'OK' ||
          results is! List ||
          results.isEmpty) {
        _setPincodeError(pickup, 'This PIN must be a valid India PIN');
        return;
      }

      final result = results.first;
      if (result is! Map) return;
      String component(String type) {
        final components = result['address_components'];
        if (components is! List) return '';
        for (final item in components.whereType<Map>()) {
          final types = item['types'];
          if (types is List && types.contains(type)) {
            return item['long_name']?.toString() ?? '';
          }
        }
        return '';
      }

      final geometry = result['geometry'];
      final location = geometry is Map ? geometry['location'] : null;
      double? coordinate(Object? coordinate) {
        if (coordinate is num) return coordinate.toDouble();
        return double.tryParse(coordinate?.toString() ?? '');
      }

      final address = result['formatted_address']?.toString() ?? '';
      final country = component('country').toUpperCase();
      if (country != 'IN' && country != 'INDIA') {
        _setPincodeError(pickup, 'PIN must be within India');
        return;
      }
      final city = component('locality').isNotEmpty
          ? component('locality')
          : component('administrative_area_level_2');
      final state = component('administrative_area_level_1');
      final latitude = location is Map ? coordinate(location['lat']) : null;
      final longitude = location is Map ? coordinate(location['lng']) : null;

      if (!mounted) return;
      setState(() {
        if (pickup) {
          pickupPincode = pincode;
          pickupAddress = address;
          pickupHouseNumber = _houseNumberFromAddress(address);
          pickupHouseNumberController.text = pickupHouseNumber;
          pickupCity = city;
          pickupState = state;
          pickupLatitude = latitude;
          pickupLongitude = longitude;
          pickupPincodeError = null;
        } else {
          dropPincode = pincode;
          dropAddress = address;
          dropCity = city;
          dropState = state;
          dropLatitude = latitude;
          dropLongitude = longitude;
          dropPincodeError = null;
        }
      });
    } catch (_) {
      _setPincodeError(pickup, 'Unable to load address from Google Maps');
    }
  }

  Future<_GeoLocation> _lookupPincodeLocation(String pincode) async {
    if (placesKey.isEmpty) {
      throw Exception('Google Maps API key is not configured');
    }
    final response = await Dio().get(
      'https://maps.googleapis.com/maps/api/geocode/json',
      queryParameters: {
        'address': '$pincode, India',
        'components': 'postal_code:$pincode|country:IN',
        'key': placesKey,
      },
    );
    final data = response.data;
    final results = data is Map ? data['results'] : null;
    if (data is! Map ||
        data['status'] != 'OK' ||
        results is! List ||
        results.isEmpty) {
      throw Exception('This PIN must be a valid India PIN');
    }
    final result = results.first;
    if (result is! Map) throw Exception('Unable to load address from PIN');
    String component(String type) {
      final components = result['address_components'];
      if (components is! List) return '';
      for (final item in components.whereType<Map>()) {
        final types = item['types'];
        if (types is List && types.contains(type)) {
          return item['long_name']?.toString() ?? '';
        }
      }
      return '';
    }

    final geometry = result['geometry'];
    final location = geometry is Map ? geometry['location'] : null;
    double? coordinate(Object? value) => value is num
        ? value.toDouble()
        : double.tryParse(value?.toString() ?? '');
    final country = component('country').toUpperCase();
    if (country != 'IN' && country != 'INDIA') {
      throw Exception('PIN must be within India');
    }
    return _GeoLocation(
      address: result['formatted_address']?.toString() ?? '',
      city: component('locality').isNotEmpty
          ? component('locality')
          : component('administrative_area_level_2'),
      pincode: pincode,
      state: component('administrative_area_level_1'),
      latitude: location is Map ? coordinate(location['lat']) : null,
      longitude: location is Map ? coordinate(location['lng']) : null,
    );
  }

  void _setPincodeError(bool pickup, String message) {
    if (!mounted) return;
    setState(() {
      if (pickup) {
        pickupPincodeError = message;
        pickupPincode = '';
        pickupPinController.clear();
        pickupAddress = 'Tap to add pickup location';
        pickupCity = '';
        pickupState = '';
        pickupLatitude = null;
        pickupLongitude = null;
      } else {
        dropPincodeError = message;
        dropPincode = '';
        pinController.clear();
        dropAddress = 'Tap to add destination';
        dropCity = '';
        dropState = '';
        dropLatitude = null;
        dropLongitude = null;
      }
    });
  }

  // ==================== Pickup Location ====================

  Future<void> _loadCurrentPickupLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw Exception('Please turn on location services');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission is required');
      }

      final Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      final place = placemarks.isNotEmpty ? placemarks.first : null;
      if (!mounted) return;
      setState(() {
        pickupLatitude = position.latitude;
        pickupLongitude = position.longitude;
        pickupAddress = [
          place?.street,
          place?.subLocality,
          place?.locality,
        ].where((value) => value?.trim().isNotEmpty == true).join(', ');
        pickupCity = place?.locality ?? place?.subAdministrativeArea ?? '';
        pickupPincode = place?.postalCode ?? '';
        pickupPinController.text = pickupPincode;
        pickupState = place?.administrativeArea ?? '';
        if (pickupAddress.isEmpty) pickupAddress = 'Current location';
        pickupHouseNumber = _houseNumberFromAddress(pickupAddress);
        pickupHouseNumberController.text = pickupHouseNumber;
      });
    } catch (error) {
      if (!mounted) return;
      setState(
        () => pickupAddress = error.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  Future<bool> _isIndiaMapLocation(gmaps.LatLng location) async {
    try {
      final places = await placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );
      if (places.isEmpty) return false;
      final place = places.first;
      final countryCode = place.isoCountryCode?.trim().toUpperCase();
      final country = place.country?.trim().toLowerCase() ?? '';
      return countryCode == 'IN' || country == 'india';
    } catch (_) {
      return false;
    }
  }

  Future<void> _pickLocationFromMap({required bool pickup}) async {
    const initial = gmaps.LatLng(22.5726, 88.3639);
    final selected = await showDialog<gmaps.LatLng>(
      context: context,
      builder: (dialogContext) {
        gmaps.LatLng? marker = initial;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(
              pickup ? 'Choose Pickup Location' : 'Choose Drop Location',
            ),
            content: SizedBox(
              width: double.maxFinite,
              height: 320,
              child: gmaps.GoogleMap(
                initialCameraPosition: const gmaps.CameraPosition(
                  target: initial,
                  zoom: 15,
                ),
                gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                  Factory<OneSequenceGestureRecognizer>(
                    () => EagerGestureRecognizer(),
                  ),
                },
                myLocationButtonEnabled: true,
                zoomControlsEnabled: true,
                markers: marker == null
                    ? {}
                    : {
                        gmaps.Marker(
                          markerId: const gmaps.MarkerId('selected_location'),
                          position: marker!,
                          draggable: true,
                          onDragEnd: (value) =>
                              setDialogState(() => marker = value),
                        ),
                      },
                onTap: (value) => setDialogState(() => marker = value),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: marker == null
                    ? null
                    : () async {
                        final isIndia = await _isIndiaMapLocation(marker!);
                        if (!isIndia) {
                          _showMessage(
                            pickup
                                ? 'Pickup location must be within India'
                                : 'Drop location must be within India',
                          );
                          return;
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, marker);
                        }
                      },
                child: const Text('Confirm'),
              ),
            ],
          ),
        );
      },
    );
    if (selected == null || !mounted) return;

    try {
      final places = await placemarkFromCoordinates(
        selected.latitude,
        selected.longitude,
      );
      if (!mounted) return;
      final place = places.isNotEmpty ? places.first : null;
      final address = [
        place?.name,
        place?.street,
        place?.subLocality,
        place?.locality,
      ].where((value) => value?.trim().isNotEmpty == true).join(', ');
      final fullAddress = address.isEmpty ? 'Selected map location' : address;
      final pincode = place?.postalCode ?? '';
      setState(() {
        if (pickup) {
          pickupAddress = fullAddress;
          pickupCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          pickupState = place?.administrativeArea ?? '';
          pickupPincode = pincode;
          pickupPinController.text = pincode;
          pickupHouseNumberController.text = _houseNumberFromAddress(
            fullAddress,
          );
          pickupHouseNumber = pickupHouseNumberController.text;
          pickupLatitude = selected.latitude;
          pickupLongitude = selected.longitude;
        } else {
          dropAddress = fullAddress;
          dropCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          dropState = place?.administrativeArea ?? '';
          dropPincode = pincode;
          pinController.text = pincode;
          houseNumberController.text = _houseNumberFromAddress(fullAddress);
          dropHouseNumber = houseNumberController.text;
          dropLatitude = selected.latitude;
          dropLongitude = selected.longitude;
        }
      });
    } catch (_) {
      _showMessage('Unable to read address from selected map location');
    }
  }

  Future<void> _updateLocationFromDraggedMarker({
    required bool pickup,
    required gmaps.LatLng location,
  }) async {
    if (!await _isIndiaMapLocation(location)) {
      _showMessage(
        pickup
            ? 'Pickup location must be within India'
            : 'Drop location must be within India',
      );
      return;
    }

    // Update the marker position immediately after validation so the map does
    // not wait for reverse-geocoding before reflecting the drag.
    if (!mounted) return;
    setState(() {
      if (pickup) {
        pickupLatitude = location.latitude;
        pickupLongitude = location.longitude;
      } else {
        dropLatitude = location.latitude;
        dropLongitude = location.longitude;
      }
    });

    try {
      final places = await placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );
      if (!mounted) return;
      final place = places.isNotEmpty ? places.first : null;
      final address = [
        place?.name,
        place?.street,
        place?.subLocality,
        place?.locality,
      ].where((value) => value?.trim().isNotEmpty == true).join(', ');
      final fullAddress = address.isEmpty ? 'Selected map location' : address;
      final pincode = place?.postalCode ?? '';

      setState(() {
        if (pickup) {
          pickupAddress = fullAddress;
          pickupCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          pickupState = place?.administrativeArea ?? '';
          pickupPincode = pincode;
          pickupPinController.text = pincode;
          pickupHouseNumberController.text = _houseNumberFromAddress(
            fullAddress,
          );
          pickupHouseNumber = pickupHouseNumberController.text;
        } else {
          dropAddress = fullAddress;
          dropCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          dropState = place?.administrativeArea ?? '';
          dropPincode = pincode;
          pinController.text = pincode;
          houseNumberController.text = _houseNumberFromAddress(fullAddress);
          dropHouseNumber = houseNumberController.text;
        }
      });
    } catch (_) {
      _showMessage('Unable to update address from map marker');
    }
  }

  Future<void> _editPickup() async {
    if (!RegExp(r'^\d{6}$').hasMatch(pickupPinController.text.trim())) {
      _showMessage('Please enter a valid pickup PIN first');
      return;
    }
    final result = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PickupEditDialog(
        initialAddress: pickupAddress,
        initialHouseNumber: pickupHouseNumber,
        initialCity: pickupCity,
        initialPincode: pickupPincode,
        initialState: pickupState,
        initialLatitude: pickupLatitude,
        initialLongitude: pickupLongitude,
        searchPlaces: _searchPlaces,
        getPlaceDetails: _getPlaceDetails,
        getPincodeLocation: _lookupPincodeLocation,
        nameController: pickupNameController,
        phoneController: pickupPhoneController,
      ),
    );
    if (result == null || !mounted) return;
    if (result.clear) {
      setState(() {
        pickupAddress = '';
        pickupHouseNumber = '';
        pickupHouseNumberController.clear();
        pickupCity = '';
        pickupPincode = '';
        pickupPinController.clear();
        pickupState = '';
        pickupLatitude = null;
        pickupLongitude = null;
      });
      return;
    }
    if (!_requireHouseNumber(result.houseNumber, 'Pickup')) return;
    setState(() {
      pickupAddress = result.address;
      pickupHouseNumber = result.houseNumber;
      pickupHouseNumberController.text = pickupHouseNumber;
      pickupCity = result.city;
      pickupPincode = result.pincode;
      pickupPinController.text = pickupPincode;
      pickupState = result.state;
      pickupLatitude = result.latitude;
      pickupLongitude = result.longitude;
    });
    if (!await _checkNationalPincode(result.pincode)) return;
    final saved = await context.read<BikescreenProvider>().savePickupLocation(
      payload: {
        'name': pickupNameController.text.trim(),
        'mobile': pickupPhoneController.text.trim(),
        'service_id': 4,
        'house_numb': pickupHouseNumberController.text.trim(),
        'street': result.address,
        'city': result.city,
        'district': result.city,
        'state': result.state,
        'pin': result.pincode,
        'country': 'India',
        'country_cde': 'IN',
        "flag": "pick",
        'lat': result.latitude,
        'lon': result.longitude,
      },
    );
    if (!mounted) return;
    _showMessage(
      saved
          ? 'Pickup location saved successfully'
          : context.read<BikescreenProvider>().errorMessage ??
                'Unable to save pickup location',
    );
  }

  Future<_GeoLocation?> _openPickupSearchDialog() async {
    final selected = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PlaceSearchDialog(
        title: 'Choose Pickup Location',
        searchPlaces: _searchPlaces,
        getPlaceDetails: _getPlaceDetails,
      ),
    );
    if (selected == null || !mounted) return selected;

    final houseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    setState(() {
      pickupAddress = selected.address;
      pickupHouseNumber = houseNumber;
      pickupHouseNumberController.text = houseNumber;
      pickupCity = selected.city;
      pickupPincode = selected.pincode;
      pickupPinController.text = selected.pincode;
      pickupState = selected.state;
      pickupLatitude = selected.latitude;
      pickupLongitude = selected.longitude;
    });
    await _openShipmentDetailsIfReady();
    return selected;
  }

  Future<void> _showPickupBottomSheet() async {
    final pickupCitySheetController = TextEditingController(text: pickupCity);
    final pickupStateSheetController = TextEditingController(text: pickupState);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _SheetControllersDisposer(
        controllers: [pickupCitySheetController, pickupStateSheetController],
        child: StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                10,
                8,
                10,
                12 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9DDE5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Pickup details',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        final selected = await _openPickupSearchDialog();
                        if (selected != null) {
                          pickupCitySheetController.text = pickupCity;
                          pickupStateSheetController.text = pickupState;
                          setSheetState(() {});
                        }
                      },
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE0E2E8)),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                pickupAddress.isEmpty
                                    ? 'Search pickup location'
                                    : pickupAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const Icon(Icons.search, color: Colors.black),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                            controller: pickupPinController,
                            hintText: 'Pickup PIN',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            // maxLength: 6,
                            onChanged: (value) {
                              pickupPincode = value;
                              _loadAddressFromPincode(value, pickup: true);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                            controller: pickupHouseNumberController,
                            hintText: 'House No',
                            onChanged: (value) => pickupHouseNumber = value,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                            controller: pickupCitySheetController,
                            hintText: 'City',
                            onChanged: (value) => pickupCity = value.trim(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                            controller: pickupStateSheetController,
                            hintText: 'State',
                            onChanged: (value) => pickupState = value.trim(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                            controller: pickupNameController,
                            hintText: 'Pickup Name',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                            controller: pickupPhoneController,
                            hintText: 'Pickup Phone',
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            // maxLength: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 45,
                      child: ElevatedButton(
                        onPressed: () async {
                          final saved = await context
                              .read<BikescreenProvider>()
                              .savePickupLocation(
                                payload: {
                                  'name': pickupNameController.text.trim(),
                                  'mobile': pickupPhoneController.text.trim(),
                                  'service_id': 4,
                                  'house_numb': pickupHouseNumberController.text
                                      .trim(),
                                  'street': pickupAddress,
                                  'city': pickupCity,
                                  'district': pickupCity,
                                  'state': pickupState,
                                  'pin': pickupPinController.text.trim(),
                                  'country': 'India',
                                  'country_cde': 'IN',
                                  'flag': 'pick',
                                  'lat': pickupLatitude,
                                  'lon': pickupLongitude,
                                },
                              );
                          if (!mounted) return;
                          Navigator.pop(sheetContext);
                          _showMessage(
                            saved
                                ? 'Pickup address saved successfully'
                                : context
                                          .read<BikescreenProvider>()
                                          .errorMessage ??
                                      'Unable to save pickup address',
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: const Text(
                          'Confirm Pickup & Continue →',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showDropBottomSheet() async {
    final dropStateSheetController = TextEditingController(text: dropState);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _SheetControllersDisposer(
        controllers: [dropStateSheetController],
        child: StatefulBuilder(
          builder: (context, setSheetState) => SafeArea(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                10,
                8,
                10,
                12 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD9DDE5),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Drop details',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      onTap: () async {
                        await _openDropSearchDialog(validateContact: false);
                        if (mounted) {
                          cityController.text = dropCity;
                          dropStateSheetController.text = dropState;
                          setSheetState(() {});
                        }
                      },
                      borderRadius: BorderRadius.circular(11),
                      child: Container(
                        height: 48,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          border: Border.all(color: const Color(0xFFE0E2E8)),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                dropAddress == 'Tap to add destination' ||
                                        dropAddress.isEmpty
                                    ? 'Search drop location'
                                    : dropAddress,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const Icon(Icons.search, color: Colors.black),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                            controller: pinController,
                            hintText: 'Drop PIN',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            maxLength: 6,
                            onChanged: (value) {
                              dropPincode = value;
                              _loadAddressFromPincode(value, pickup: false);
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                            controller: houseNumberController,
                            hintText: 'Drop House No',
                            onChanged: (value) => dropHouseNumber = value,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                            controller: cityController,
                            hintText: 'Drop city',
                            onChanged: (value) => dropCity = value,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                            controller: dropStateSheetController,
                            hintText: 'Drop state',
                            onChanged: (value) => dropState = value,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _textField(
                            controller: receiverNameController,
                            hintText: 'Drop name',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _textField(
                            controller: mobileController,
                            hintText: 'Drop phone',
                            keyboardType: TextInputType.phone,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            maxLength: 10,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    SizedBox(
                      height: 45,
                      child: ElevatedButton(
                        onPressed: () async {
                          final saved = await context
                              .read<BikescreenProvider>()
                              .saveDropLocation(
                                payload: {
                                  'name': receiverNameController.text.trim(),
                                  'mobile': mobileController.text.trim(),
                                  'service_id': 4,
                                  'house_numb': houseNumberController.text.trim(),
                                  'street': dropAddress,
                                  'city': dropCity,
                                  'district': dropCity,
                                  'state': dropState,
                                  'pin': pinController.text.trim(),
                                  'country': 'India',
                                  'country_cde': 'IN',
                                  'flag': 'drop',
                                  'lat': dropLatitude,
                                  'lon': dropLongitude,
                                },
                              );
                          if (!mounted) return;
                          Navigator.pop(sheetContext);
                          _showMessage(
                            saved
                                ? 'Drop address saved successfully'
                                : context
                                          .read<BikescreenProvider>()
                                          .errorMessage ??
                                      'Unable to save drop address',
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        child: const Text(
                          'Confirm Drop & Continue →',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openSavedLocations() async {
    final provider = context.read<BikescreenProvider>();
    await provider.loadLocations(serviceId: 4);
    if (!mounted) return;
    if (provider.errorMessage != null && provider.locations.isEmpty) {
      _showMessage(provider.errorMessage!);
      return;
    }
    final pickupLocations = provider.locations
        .where((location) => location.flag.trim().toLowerCase() == 'pick')
        .toList();
    if (pickupLocations.isEmpty) {
      _showMessage('No saved pickup addresses found');
      return;
    }
    final selected = await showDialog<SavedLocation>(
      context: context,
      builder: (_) => _SavedLocationDialog(
        title: 'Select Pickup Location',
        locations: pickupLocations,
      ),
    );
    if (selected == null || !mounted) return;
    final selectedHouseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    setState(() {
      pickupNameController.text = selected.name;
      pickupPhoneController.text = selected.mobile;
      pickupAddress = selected.address;
      pickupHouseNumber = selectedHouseNumber;
      pickupHouseNumberController.text = pickupHouseNumber;
      pickupCity = selected.city;
      pickupPincode = selected.pincode;
      pickupPinController.text = pickupPincode;
      pickupState = selected.state;
      pickupLatitude = selected.latitude;
      pickupLongitude = selected.longitude;
    });
    if (!await _checkNationalPincode(selected.pincode)) return;
    final saved = await context.read<BikescreenProvider>().savePickupLocation(
      payload: {
        'name': pickupNameController.text.trim(),
        'mobile': pickupPhoneController.text.trim(),
        'service_id': 4,
        'house_numb': pickupHouseNumberController.text.trim(),
        'street': selected.address,
        'city': selected.city,
        'district': selected.city,
        'state': selected.state,
        'pin': selected.pincode,
        'country': 'India',
        'country_cde': 'IN',
        "flag": "pick",
        'lat': selected.latitude,
        'lon': selected.longitude,
        'flag': 'pickup',
      },
    );
    if (!mounted) return;
    _showMessage(
      saved
          ? 'Pickup address saved successfully'
          : context.read<BikescreenProvider>().errorMessage ??
                'Unable to save pickup address',
    );
  }

  Future<void> _openSavedDropLocations() async {
    if (!_validateDropContact()) return;
    final provider = context.read<BikescreenProvider>();
    await provider.loadLocations(serviceId: 4);
    if (!mounted) return;
    if (provider.errorMessage != null && provider.locations.isEmpty) {
      _showMessage(provider.errorMessage!);
      return;
    }
    final dropLocations = provider.locations
        .where((location) => location.flag.trim().toLowerCase() == 'drop')
        .toList();
    if (dropLocations.isEmpty) {
      _showMessage('No saved drop addresses found');
      return;
    }
    final selected = await showDialog<SavedLocation>(
      context: context,
      builder: (_) => _SavedLocationDialog(
        title: 'Select Drop Location',
        locations: dropLocations,
      ),
    );
    if (selected == null || !mounted) return;
    final selectedHouseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    if (!_requireHouseNumber(selectedHouseNumber, 'Drop')) return;
    setState(() {
      receiverNameController.text = selected.name;
      mobileController.text = selected.mobile;
      dropAddress = selected.address;
      dropHouseNumber = selectedHouseNumber;
      houseNumberController.text = selectedHouseNumber;
      dropCity = selected.city;
      dropPincode = selected.pincode;
      pinController.text = dropPincode;
      dropState = selected.state;
      dropLatitude = selected.latitude;
      dropLongitude = selected.longitude;
      addressController.text = dropAddress;
      cityController.text = dropCity;
    });
    if (!await _checkNationalPincode(selected.pincode)) return;
    if (await _rejectUnserviceableKolkataRoute()) return;
    final saved = await context.read<BikescreenProvider>().saveDropLocation(
      payload: {
        'name': receiverNameController.text.trim(),
        'mobile': mobileController.text.trim(),
        'service_id': 4,
        'house_numb': houseNumberController.text.trim(),
        'street': selected.address,
        'city': selected.city,
        'district': selected.city,
        'state': selected.state,
        'pin': selected.pincode,
        'country': 'India',
        'country_cde': 'IN',
        'lat': selected.latitude,
        'lon': selected.longitude,
        'flag': 'drop',
      },
    );
    if (!mounted) return;
    _showMessage(
      saved
          ? 'Drop address saved successfully'
          : context.read<BikescreenProvider>().errorMessage ??
                'Unable to save drop address',
    );
    if (saved) await _openPackageSelection();
  }

  // ==================== Drop Location ====================

  Future<void> _openDropSearchDialog({bool validateContact = true}) async {
    if (validateContact && !_validateDropContact()) return;
    if (placesKey.isEmpty) {
      _showMessage('Google Places API key is not configured');
      return;
    }
    final selected = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PlaceSearchDialog(
        title: 'Choose Drop Location',
        searchPlaces: _searchPlaces,
        getPlaceDetails: _getPlaceDetails,
      ),
    );
    if (selected == null || !mounted) return;
    final selectedHouseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    setState(() {
      dropAddress = selected.address;
      dropHouseNumber = selectedHouseNumber;
      houseNumberController.text = selectedHouseNumber;
      dropCity = selected.city;
      dropPincode = selected.pincode;
      dropState = selected.state;
      dropLatitude = selected.latitude;
      dropLongitude = selected.longitude;
      addressController.text = dropAddress;
      cityController.text = dropCity;
      pinController.text = dropPincode;
    });
    if (!await _checkNationalPincode(selected.pincode)) return;
    if (await _rejectUnserviceableKolkataRoute()) return;
    final saved = await context.read<BikescreenProvider>().saveDropLocation(
      payload: {
        'name': receiverNameController.text.trim(),
        'mobile': mobileController.text.trim(),
        'service_id': 4,
        'house_numb': houseNumberController.text.trim(),
        'street': selected.address,
        'city': selected.city,
        'district': selected.city,
        'state': selected.state,
        'pin': selected.pincode,
        'country': 'India',
        'country_cde': 'IN',
        'lat': selected.latitude,
        'lon': selected.longitude,
        'flag': 'drop',
      },
    );
    if (!mounted) return;
    _showMessage(
      saved
          ? 'Drop address saved successfully'
          : context.read<BikescreenProvider>().errorMessage ??
                'Unable to save drop address',
    );
  }

  void _dropLocationAction() {
    if (dropAddress == 'Tap to add destination') {
      _openDropSearchDialog();
    } else {
      _editDrop();
    }
  }

  Future<void> _editDrop() async {
    // if (!RegExp(r'^\d{6}$').hasMatch(pinController.text.trim())) {
    //   _showMessage('Please enter a valid drop PIN first');
    //   return;
    // }
    if (!_validateDropContact()) return;
    if (placesKey.isEmpty) {
      _showMessage('Google Places API key is not configured');
      return;
    }
    final selected = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PickupEditDialog(
        title: 'Edit Drop Location',
        initialAddress: dropAddress,
        initialHouseNumber: dropHouseNumber,
        initialCity: dropCity,
        initialPincode: dropPincode,
        initialState: dropState,
        initialLatitude: dropLatitude,
        initialLongitude: dropLongitude,
        searchPlaces: _searchPlaces,
        getPlaceDetails: _getPlaceDetails,
        getPincodeLocation: _lookupPincodeLocation,
        nameController: receiverNameController,
        phoneController: mobileController,
      ),
    );
    if (selected == null || !mounted) return;
    if (selected.clear) {
      setState(() {
        dropAddress = 'Tap to add destination';
        dropHouseNumber = '';
        houseNumberController.clear();
        dropCity = '';
        dropPincode = '';
        pinController.clear();
        dropState = '';
        dropLatitude = null;
        dropLongitude = null;
        addressController.clear();
        cityController.clear();
      });
      return;
    }
    final selectedHouseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    if (!_requireHouseNumber(selectedHouseNumber, 'Drop')) return;
    setState(() {
      dropAddress = selected.address;
      dropHouseNumber = selectedHouseNumber;
      houseNumberController.text = dropHouseNumber;
      dropCity = selected.city;
      dropPincode = selected.pincode;
      dropState = selected.state;
      dropLatitude = selected.latitude;
      dropLongitude = selected.longitude;
      addressController.text = dropAddress;
      cityController.text = dropCity;
      pinController.text = dropPincode;
    });
    if (!await _checkNationalPincode(selected.pincode)) return;
    if (await _rejectUnserviceableKolkataRoute()) return;
    final saved = await context.read<BikescreenProvider>().saveDropLocation(
      payload: {
        'name': receiverNameController.text.trim(),
        'mobile': mobileController.text.trim(),
        'service_id': 4,
        'house_numb': houseNumberController.text.trim(),
        'street': selected.address,
        'city': selected.city,
        'district': selected.city,
        'state': selected.state,
        'pin': selected.pincode,
        'country': 'India',
        'country_cde': 'IN',
        'lat': selected.latitude,
        'lon': selected.longitude,
        'flag': 'drop',
      },
    );
    if (!mounted) return;
    _showMessage(
      saved
          ? 'Drop location saved successfully'
          : context.read<BikescreenProvider>().errorMessage ??
                'Unable to save drop location',
    );
  }

  // ==================== Helper Methods ====================

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  bool _validateDropContact() {
    final name = receiverNameController.text.trim();
    final phone = mobileController.text.trim();
    // if (name.isEmpty) {
    //   _showMessage('Please enter drop name first');
    //   return false;
    // }
    // if (phone.length != 10) {
    //   _showMessage('Please enter a valid 10-digit drop phone number first');
    //   return false;
    // }
    return true;
  }

  bool _requireHouseNumber(String value, String locationLabel) {
    // if (value.trim().isEmpty) {
    //   _showMessage('Please enter $locationLabel house number before saving');
    //   return false;
    // }
    return true;
  }

  void _onPiecesChanged(String value) {
    if (selectedPackageType != 'Non-document') return;
    final count = int.tryParse(value) ?? 0;
    setState(() {
      _syncPackageBoxes(count);
    });
  }

  void _syncPackageBoxes(int count) {
    final safeCount = count < 0 ? 0 : count;
    while (packageBoxes.length < safeCount) {
      packageBoxes.add(PackageBox());
    }
    while (packageBoxes.length > safeCount) {
      packageBoxes.last.dispose();
      packageBoxes.removeLast();
    }
  }

  // ==================== Widget Builders ====================

  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(left: 20, top: 7, bottom: 3),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF536078),
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String hintText,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    String? errorText,
    bool readOnly = false,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return TextField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      style: const TextStyle(color: Color(0xFF536078), fontSize: 16),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF536078), fontSize: 16),
        filled: true,
        fillColor: Colors.white,
        errorText: errorText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFFE1E1E6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xFF17249B), width: 1.5),
        ),
      ),
    );
  }

  Widget _locationCard() {
    return Column(
      children: [
        _nationalLocationCard(pickup: true),
        const SizedBox(height: 8),
        _nationalLocationCard(pickup: false),
      ],
    );
  }

  Widget _nationalLocationCard({required bool pickup}) {
    const showInlineLocationFields = false;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          _nationalLocationHeader(pickup: pickup),
          // ignore: dead_code
          if (showInlineLocationFields) ...[
            const SizedBox(height: 4),
            _pincodeRow(pickup: false),
            const SizedBox(height: 4),
            _contactRow(
              nameController: receiverNameController,
              phoneController: mobileController,
              nameLabel: 'DROP NAME',
              phoneLabel: 'DROP PHONE',
              nameHint: 'Drop name',
              phoneHint: 'Drop phone',
            ),
          ],
          const SizedBox(height: 4),
          _locationRow(
            pickup ? 'PICKUP' : 'DROP',
            pickup ? pickupAddress : dropAddress,
            pickup ? pickupCity : dropCity,
            pickup ? pickupPincode : dropPincode,
            pickup,
            pickup
                ? () => _showPickupBottomSheet()
                : () => _showDropBottomSheet(),
            onEdit: pickup
                ? () => _showPickupBottomSheet()
                : () => _showDropBottomSheet(),
          ),
        ],
      ),
    );
  }

  Widget _pincodeRow({required bool pickup}) {
    final controller = pickup ? pickupPinController : pinController;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _label(pickup ? 'PICKUP PIN' : 'DROP PIN'),
              _textField(
                controller: controller,
                hintText: pickup ? 'Pickup PIN' : 'Drop PIN',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                onChanged: (value) =>
                    _loadAddressFromPincode(value, pickup: pickup),
                onSubmitted: (value) =>
                    _loadAddressFromPincode(value, pickup: pickup),
                errorText: pickup ? pickupPincodeError : dropPincodeError,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _nationalLocationHeader({required bool pickup}) {
    final accent = pickup ? const Color(0xFFFFB800) : const Color(0xFF5EA8FF);
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: pickup ? const Color(0xFF121214) : const Color(0xFF1E2B43),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 10,
            backgroundColor: accent,
            child: Text(
              pickup ? 'P' : 'D',
              style: const TextStyle(
                color: Colors.black,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            pickup ? 'PICKUP' : 'DROP',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: pickup ? _openSavedLocations : _openSavedDropLocations,

            // onPressed: pickup ? _showPickupBottomSheet : _showDropBottomSheet,
            icon: const Icon(Icons.folder, size: 22),
            label: const Text('SAVED ADDRESS'),
            style: TextButton.styleFrom(
              foregroundColor: accent,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
              side: BorderSide(color: accent.withOpacity(.5)),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /*
  Widget _locationCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 10, 16, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(
            color: Color(0x18000000),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // InkWell(
          //   onTap: _openSavedLocations,
          //   borderRadius: BorderRadius.circular(12),
          //   child: Container(
          //     height: 49,
          //     padding: const EdgeInsets.symmetric(horizontal: 14),
          //     decoration: BoxDecoration(
          //       color: const Color(0xFFF8F8FC),
          //       borderRadius: BorderRadius.circular(12),
          //       border: Border.all(color: const Color(0xFFE1E1E6)),
          //     ),
          //     child: const Row(
          //       children: [
          //         Icon(Icons.search, color: Color(0xFF667085), size: 23),
          //         SizedBox(width: 12),
          //         Expanded(
          //           child: Text(
          //             'Search saved pickup location',
          //             style: TextStyle(color: Color(0xFF667085), fontSize: 14),
          //           ),
          //         ),
          //         Icon(Icons.keyboard_arrow_down, color: Color(0xFF667085)),
          //       ],
          //     ),
          //   ),
          // ),
          const SizedBox(height: 5),
          _contactRow(
            nameController: pickupNameController,
            phoneController: pickupPhoneController,
            nameLabel: 'PICKUP NAME',
            phoneLabel: 'PICKUP PHONE',
            nameHint: 'Pickup name',
            phoneHint: 'Pickup phone',
          ),
          const SizedBox(height: 10),
          _locationRow(
            'PICKUP',
            pickupAddress,
            pickupCity,
            pickupPincode,
            true,
            _editPickup,
          ),
          const Padding(
            padding: EdgeInsets.only(left: 6),
            child: Divider(height: 20),
          ),
          // InkWell(
          //   onTap: _openSavedDropLocations,
          //   borderRadius: BorderRadius.circular(12),
          //   child: Container(
          //     height: 49,
          //     padding: const EdgeInsets.symmetric(horizontal: 14),
          //     decoration: BoxDecoration(
          //       color: const Color(0xFFF8F8FC),
          //       borderRadius: BorderRadius.circular(12),
          //       border: Border.all(color: const Color(0xFFE1E1E6)),
          //     ),
          //     child: const Row(
          //       children: [
          //         Icon(Icons.search, color: Color(0xFF667085), size: 23),
          //         SizedBox(width: 12),
          //         Expanded(
          //           child: Text(
          //             'Search saved drop location',
          //             style: TextStyle(color: Color(0xFF667085), fontSize: 14),
          //           ),
          //         ),
          //         Icon(Icons.keyboard_arrow_down, color: Color(0xFF667085)),
          //       ],
          //     ),
          //   ),
          // ),
          const SizedBox(height: 12),
          _contactRow(
            nameController: receiverNameController,
            phoneController: mobileController,
            nameLabel: 'DROP NAME',
            phoneLabel: 'DROP PHONE',
            nameHint: 'Drop name',
            phoneHint: 'Drop phone',
          ),
          const SizedBox(height: 10),
          _locationRow(
            'DROP',
            dropAddress,
            dropCity,
            dropPincode,
            false,
            _dropLocationAction,
          ),
        ],
      ),
    );
  }

  */

  Widget _contactRow({
    required TextEditingController nameController,
    required TextEditingController phoneController,
    required String nameLabel,
    required String phoneLabel,
    required String nameHint,
    required String phoneHint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(nameLabel),
                _textField(controller: nameController, hintText: nameHint),
              ],
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(phoneLabel),
                _textField(
                  controller: phoneController,
                  hintText: phoneHint,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  maxLength: 10,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _locationRow(
    String label,
    String address,
    String city,
    String pincode,
    bool pickup,
    VoidCallback onTap, {
    VoidCallback? onEdit,
  }) {
    final editAction = onEdit ?? onTap;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: GestureDetector(
              onTap: () => _pickLocationFromMap(pickup: pickup),
              child: Column(
                children: [
                  Icon(
                    Icons.map_outlined,
                    size: 22,
                    color: pickup ? const Color(0xFFFFB800) : Colors.black,
                  ),
                  if (pickup)
                    Container(
                      width: 2,
                      height: 26,
                      color: const Color(0xFFD9DCE5),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Color(0xFF8A8F9C),
                      fontSize: 11,
                      letterSpacing: .8,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    address,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: pickup ? FontWeight.w700 : FontWeight.normal,
                      color: pickup ? Colors.black : const Color(0xFF8A8F9C),
                    ),
                  ),
                  if (city.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      city,
                      style: const TextStyle(
                        color: Color(0xFF8A8F9C),
                        fontSize: 13,
                      ),
                    ),
                  ],
                  if (pincode.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      'PIN: $pincode',
                      style: const TextStyle(
                        color: Color(0xFF8A8F9C),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          TextButton.icon(
            onPressed: editAction,
            icon: const Icon(
              Icons.edit_outlined,
              size: 16,
              color: Colors.black,
            ),
            label: const Text(
              'Edit',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 15,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _packageTypeCard({
    required String title,
    required IconData icon,
    required String packageType,
  }) {
    final isSelected = selectedPackageType == packageType;
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedPackageType = packageType;
          if (packageType == 'Non-document') {
            _syncPackageBoxes(int.tryParse(piecesController.text) ?? 1);
          } else {
            for (final box in packageBoxes) {
              box.dispose();
            }
            packageBoxes.clear();
          }
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 68,
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFEFF8FF) : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: isSelected ? const Color(0xFF00A6A6) : Colors.transparent,
            width: 2,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? const Color(0xFF008C8C) : Colors.brown,
              size: 25,
            ),
            const SizedBox(height: 3),
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _packageSizeChip(String size) {
    final isSelected = selectedPackageSize == size;
    return GestureDetector(
      onTap: () {
        setState(() {
          selectedPackageSize = size;
          if (size == '0 - 500g') {
            approximateWeightController.text = '0.5';
          } else if (size == '500g - 1kg') {
            approximateWeightController.text = '1';
          } else {
            approximateWeightController.clear();
          }
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF2FFFF) : const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF009B9B)
                : const Color(0xFFD0D0D0),
          ),
        ),
        child: Text(
          size,
          style: TextStyle(
            color: isSelected ? const Color(0xFF008C8C) : Colors.black,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _packageBoxesWidget() {
    final totalWeight = packageBoxes.fold<double>(
      0,
      (total, box) => total + box.volumetricWeight,
    );
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFE1E1E6)),
      ),
      child: Column(
        children: [
          ...List.generate(
            packageBoxes.length,
            (index) => _boxCard(box: packageBoxes[index], index: index),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F4FF),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              'Total Volumetric Weight: ${totalWeight.toStringAsFixed(2)} kg',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _boxCard({required PackageBox box, required int index}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0xFFD9D9D9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Box ${index + 1}',
                style: const TextStyle(
                  color: Color(0xFF536078),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (packageBoxes.length > 1)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      box.dispose();
                      packageBoxes.removeAt(index);
                      piecesController.text = packageBoxes.length.toString();
                      _packageBoxesVersion.value++;
                    });
                  },
                  child: const CircleAvatar(
                    radius: 12,
                    backgroundColor: Colors.redAccent,
                    child: Icon(Icons.close, color: Colors.white, size: 15),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Column(
            children: [
              _dimensionField(
                controller: box.lengthController,
                hintText: 'Length (cm)',
              ),
              const SizedBox(height: 8),
              _dimensionField(
                controller: box.breadthController,
                hintText: 'Breadth (cm)',
              ),
              const SizedBox(height: 8),
              _dimensionField(
                controller: box.heightController,
                hintText: 'Height (cm)',
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Volumetric Weight: ${box.volumetricWeight.toStringAsFixed(2)} kg',
            style: const TextStyle(
              color: Color(0xFF536078),
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dimensionField({
    required TextEditingController controller,
    required String hintText,
  }) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      onChanged: (_) {
        setState(() {});
        _packageBoxesVersion.value++;
      },
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF536078), fontSize: 13),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: Color(0xFFD6D6D6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(5),
          borderSide: const BorderSide(color: Color(0xFF00A6A6)),
        ),
      ),
    );
  }

  bool _isKolkataLocation(String city, String address, String pincode) {
    // Kolkata PIN codes start with 700. This also covers areas such as
    // Salt Lake, where the city name is not returned as Kolkata.
    if (RegExp(r'^700\d{3}$').hasMatch(pincode.trim())) return true;
    final value = '$city $address'.toLowerCase();
    return value.contains('kolkata') || value.contains('calcutta');
  }

  Future<void> _showUnserviceableRouteAlert() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Service unavailable'),
        content: const Text(
          'Pickup and drop are both within Kolkata. National delivery is not '
          'available for this route. Please choose a different pickup or drop '
          'location.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      pickupAddress = 'Tap to add pickup location';
      pickupCity = '';
      pickupPincode = '';
      pickupState = '';
      pickupLatitude = null;
      pickupLongitude = null;
      pickupPinController.clear();
      dropAddress = 'Tap to add destination';
      dropCity = '';
      dropPincode = '';
      dropState = '';
      dropLatitude = null;
      dropLongitude = null;
      pinController.clear();
      addressController.clear();
      cityController.clear();
    });
  }

  Future<bool> _rejectUnserviceableKolkataRoute() async {
    if (!_isKolkataLocation(pickupCity, pickupAddress, pickupPincode) ||
        !_isKolkataLocation(dropCity, dropAddress, dropPincode)) {
      return false;
    }
    await _showUnserviceableRouteAlert();
    return true;
  }

  Future<bool> _checkNationalPincode(
    String pincode, {
    bool showSuccess = false,
  }) async {
    final value = pincode.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(value)) {
      _showMessage('Please enter a valid 6-digit pincode');
      return false;
    }
    final provider = context.read<NationalProvider>();
    final serviceable = await provider.checkPincode(value);
    if (!mounted) return false;
    if (!serviceable) {
      _showMessage(
        provider.errorMessage ??
            provider.result?.message ??
            'Sorry, this pincode is not serviceable.',
      );
      return false;
    }
    if (showSuccess) _showMessage('Pincode is serviceable');
    return true;
  }

  Future<void> _reviewAndConfirm() async {
    FocusScope.of(context).unfocus();
    if (selectedPackageType == 'Non-document') {
      if (packageBoxes.isEmpty) {
        _showMessage('Please add at least one package box');
        return;
      }
      for (var index = 0; index < packageBoxes.length; index++) {
        final box = packageBoxes[index];
        final length = double.tryParse(box.lengthController.text.trim()) ?? 0;
        final breadth =
            double.tryParse(box.breadthController.text.trim()) ?? 0;
        final height = double.tryParse(box.heightController.text.trim()) ?? 0;
        if (length <= 0 || breadth <= 0 || height <= 0) {
          _showMessage('Please enter Length, Breadth and Height for Box ${index + 1}');
          return;
        }
      }
    }
    if (!await _checkNationalPincode(pickupPincode) ||
        !await _checkNationalPincode(dropPincode)) {
      return;
    }
    if (await _rejectUnserviceableKolkataRoute()) return;
    // if (pickupNameController.text.trim().isEmpty ||
    //     pickupPhoneController.text.trim().length != 10 ||
    //     receiverNameController.text.trim().isEmpty ||
    //     mobileController.text.trim().length != 10
    //     ) {
    //   // ScaffoldMessenger.of(context).showSnackBar(
    //   //   const SnackBar(
    //   //     content: Text(
    //   //       'Please enter pickup and drop name with valid 10-digit phone number',
    //   //     ),
    //   //   ),
    //   // );
    //   return;
    // }
    final approximateWeight =
        double.tryParse(approximateWeightController.text) ?? 0;
    final volumetricWeight = packageBoxes.fold<double>(
      0,
      (total, box) => total + box.volumetricWeight,
    );
    final weight = approximateWeight > 0 ? approximateWeight : 1.0;
    final boxes = packageBoxes.isEmpty
        ? [
            {
              'pieces': int.tryParse(piecesController.text) ?? 1,
              'length': 0,
              'breadth': 0,
              'height': 0,
              'weight': weight,
            },
          ]
        : packageBoxes
              .map(
                (box) => {
                  'pieces': 1,
                  'length': double.tryParse(box.lengthController.text) ?? 0,
                  'breadth': double.tryParse(box.breadthController.text) ?? 0,
                  'height': double.tryParse(box.heightController.text) ?? 0,
                  'weight': weight,
                },
              )
              .toList();
    final preferences = await SharedPreferences.getInstance();
    final paymentMode =
        preferences
            .getString(HomeService.profilePaymentModeKey)
            ?.trim()
            .toLowerCase()
            .replaceAll(RegExp(r'[\s_-]'), '') ??
        '';
    final isPrepaid = paymentMode == 'prepaid';
    final paymentModeLabel = isPrepaid ? 'Pre-Paid' : 'Post-Paid';
    final ratesPayload = <String, dynamic>{
      'service_id': 4,
      'package_type_id': 1,
      'weight': weight,
      'pickup_pincode': pickupPincode.trim(),
      'delivery_pincode': dropPincode.trim(),
      // The rates endpoint accepts prepaid as the rate-calculation type.
      // The actual post-paid order is created later using payment_mode.
      'payment_type': 'prepaid',
      'payment_mode': paymentModeLabel,
      'drop_lat': dropLatitude ?? 0,
      'pickup_lat': pickupLatitude ?? 0,
      'pickup_lng': pickupLongitude ?? 0,
      'drop_lng': dropLongitude ?? 0,
      'rate_type': 'forward',
    };
    final orderPayload = <String, dynamic>{
      'order_type': 'domestic',
      'service_id': 4,
      'sub_service_id': 5,
      'pickup_date': DateTime.now().toIso8601String().split('T').first,
      'payment_method': isPrepaid ? 'ONLINE' : 'COD',
      'payment_mode': paymentModeLabel,
      'price': 0,
      'package_type_id': 1,
      'pieces': int.tryParse(piecesController.text) ?? 1,
      'dead_weight': weight,
      'volumetric_weight': volumetricWeight,
      'chargeable_weight': weight > volumetricWeight
          ? weight
          : volumetricWeight,
      'hsn_code': '8517',
      'boxes': boxes,
      'pickup': {
        'name': pickupNameController.text.trim(),
        'mobile': pickupPhoneController.text.trim(),
        'address': pickupAddress,
        'house_no': pickupHouseNumber.trim(),
        'city': pickupCity,
        'state': pickupState,
        'pincode': pickupPincode,
        'lat': pickupLatitude ?? 0,
        'lng': pickupLongitude ?? 0,
        'country': 'India',
      },
      'drop': {
        'name': receiverNameController.text.trim(),
        'mobile': mobileController.text.trim(),
        'address': dropAddress,
        'house_no': dropHouseNumber.trim(),
        'city': dropCity,
        'state': dropState,
        'pincode': dropPincode,
        'lat': dropLatitude ?? 0,
        'lng': dropLongitude ?? 0,
        'country': 'India',
      },
    };
    final provider = context.read<NationalProvider>();
    NationalRateResponse? rates = await provider.loadRates(
      payload: ratesPayload,
    );
    if (!mounted) return;
    if (rates == null || rates.rates.isEmpty) {
      _showMessage(provider.errorMessage ?? 'No courier rates available');
      return;
    }
    await preferences.setString(
      'national_rates_response',
      rates == null ? '' : jsonEncode(rates.raw),
    );
    await preferences.setString(
      'national_rates_payload',
      jsonEncode(ratesPayload),
    );
    await preferences.setString(
      'national_order_payload',
      jsonEncode(orderPayload),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Shipment'),
        content: SingleChildScrollView(
          child: Text(
            'Package\n'
            'Type: $selectedPackageType\n'
            'Size: $selectedPackageSize\n'
            'Pieces: ${piecesController.text}\n'
            'Weight: ${weight.toStringAsFixed(2)} kg\n\n'
            'From\n'
            'Name: ${pickupNameController.text.trim()}\n'
            'Phone: ${pickupPhoneController.text.trim()}\n'
            'Address: $pickupAddress\n'
            'City: $pickupCity\n'
            'State: $pickupState\n'
            'Pincode: $pickupPincode\n\n'
            'To\n'
            'Name: ${receiverNameController.text.trim()}\n'
            'Phone: ${mobileController.text.trim()}\n'
            'Address: $dropAddress\n'
            'City: $dropCity\n'
            'State: $dropState\n'
            'Pincode: $dropPincode\n\n'
            'Payment\n'
            'Method: $paymentModeLabel',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChooseCourier(
          approximateWeightKg: approximateWeight,
          volumetricWeightKg: volumetricWeight,
          origin: pickupCity.isEmpty ? 'Pickup' : pickupCity,
          destination: dropCity.isEmpty ? 'Drop' : dropCity,
          rates: rates,
          orderPayload: orderPayload,
          onDropDetailsRequired: () {
            Navigator.of(context).pop();
            Navigator.of(context).pop();
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _showDropBottomSheet();
            });
          },
        ),
      ),
    );
  }

  Future<void> _showShipmentDetailsDialog() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Shipment details'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label('DELIVERY ADDRESS'),
                _textField(
                  controller: addressController,
                  hintText: 'Full address',
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('PICKUP HOUSE NO'),
                          _textField(
                            controller: pickupHouseNumberController,
                            hintText: 'Pickup House No',
                            onChanged: (value) => pickupHouseNumber = value,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('DROP HOUSE NO'),
                          _textField(
                            controller: houseNumberController,
                            hintText: 'Drop House No',
                            onChanged: (value) => dropHouseNumber = value,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('APPROX. WEIGHT (KG)'),
                          _textField(
                            controller: approximateWeightController,
                            hintText: 'e.g. 2.5',
                            keyboardType: TextInputType.number,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('CITY'),
                          _textField(
                            controller: cityController,
                            hintText: 'City',
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('PICKUP PIN'),
                          _textField(
                            controller: pickupPinController,
                            hintText: 'Pickup PIN',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            maxLength: 6,
                            onChanged: (value) => pickupPincode = value,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('DROP PIN'),
                          _textField(
                            controller: pinController,
                            hintText: 'Drop PIN',
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            maxLength: 6,
                            onChanged: (value) => dropPincode = value,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (_validatePackageFields()) Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _openShipmentDetailsIfReady() async {
    if (pickupAddress.trim().isEmpty ||
        pickupAddress == 'Fetching current location...' ||
        pickupAddress == 'Tap to add pickup location' ||
        dropAddress.trim().isEmpty ||
        dropAddress == 'Tap to add destination') {
      return;
    }
    await _openShipmentDetails();
  }

  Future<void> _openShipmentDetails() async {
    FocusScope.of(context).unfocus();
    if (pickupAddress.trim().isEmpty ||
        pickupAddress == 'Fetching current location...' ||
        pickupAddress == 'Tap to add pickup location') {
      _showMessage('Please enter pickup full address first');
      return;
    }
    if (dropAddress.trim().isEmpty || dropAddress == 'Tap to add destination') {
      _showMessage('Please enter drop full address first');
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShipmentDetails(
          addressController: addressController,
          pickupHouseNumberController: pickupHouseNumberController,
          dropHouseNumberController: houseNumberController,
          cityController: cityController,
          pickupPinController: pickupPinController,
          dropPinController: pinController,
          approximateWeightController: approximateWeightController,
          onAddressChanged: (value) => setState(() {
            dropAddress = value;
          }),
          onPickupHouseNumberChanged: (value) => pickupHouseNumber = value,
          onDropHouseNumberChanged: (value) => dropHouseNumber = value,
          onCityChanged: (value) => setState(() {
            dropCity = value;
          }),
          onPickupPincodeChanged: (value) => pickupPincode = value,
          onDropPincodeChanged: (value) => setState(() {
            dropPincode = value;
            pinController.text = value;
          }),
          onNext: () async => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  Future<void> _openPackageSelection() async {
    FocusScope.of(context).unfocus();
    if (await _rejectUnserviceableKolkataRoute()) return;
    if (!mounted) return;
    if (!_validatePackageFields()) {
      // await _showShipmentDetailsDialog();
      if (!mounted || !_validatePackageFields()) return;
    }

    // ShipmentDetails is the editable step. Validate again here so changes
    // made on that screen cannot bypass the existing checks.
    final pickupServiceable = await _checkNationalPincode(
      pickupPinController.text.trim(),
    );
    if (!pickupServiceable || !mounted) return;

    final dropServiceable = await _checkNationalPincode(
      pinController.text.trim(),
    );
    if (!dropServiceable || !mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NationalDetailsNext(
          selectedPackageType: selectedPackageType,
          selectedPackageSize: selectedPackageSize,
          onPackageTypeChanged: (value) => setState(() {
            selectedPackageType = value;
          }),
          onPackageSizeChanged: (value) => setState(() {
            selectedPackageSize = value;
            if (value == '0 - 500g') {
              approximateWeightController.text = '0.5';
            } else if (value == '500g - 1kg') {
              approximateWeightController.text = '1';
            }
          }),
          piecesController: piecesController,
          weightController: approximateWeightController,
          onPiecesChanged: _onPiecesChanged,
          packageBoxesBuilder: _packageBoxesWidget,
          packageBoxesVersion: _packageBoxesVersion,
          onReviewAndConfirm: _reviewAndConfirm,
        ),
      ),
    );
  }

  bool _validatePackageFields() {
    final fullAddress = addressController.text.trim();
    final pickupHouseNo = pickupHouseNumberController.text.trim();
    final dropHouseNo = houseNumberController.text.trim();
    final approximateWeight = approximateWeightController.text.trim();
    final city = cityController.text.trim();
    final pickupPin = pickupPinController.text.trim();
    final dropPin = pinController.text.trim();
    final dropName = receiverNameController.text.trim();
    final dropPhone = mobileController.text.trim();

    if (pickupAddress.trim().isEmpty ||
        pickupAddress == 'Fetching current location...') {
      _showMessage('Please enter pickup full address');
      return false;
    }
    if (fullAddress.isEmpty ||
        dropAddress.trim().isEmpty ||
        dropAddress == 'Tap to add destination') {
      _showMessage('Please enter drop full address');
      return false;
    }
    // if (pickupHouseNo.isEmpty) {
    //   _showMessage('Please enter pickup house number');
    //   return false;
    // }
    // if (dropHouseNo.isEmpty) {
    //   _showMessage('Please enter drop house number');
    //   return false;
    // }
    if ((double.tryParse(approximateWeight) ?? 0) <= 0) {
      _showMessage('Please enter approximate weight');
      return false;
    }
    if (city.isEmpty) {
      _showMessage('Please enter city');
      return false;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(pickupPin)) {
      _showMessage('Please enter a valid 6-digit pickup PIN');
      return false;
    }
    if (!RegExp(r'^\d{6}$').hasMatch(dropPin)) {
      _showMessage('Please enter a valid 6-digit drop PIN');
      return false;
    }
    // if (dropName.isEmpty) {
    //   _showMessage('Please enter drop name');
    //   return false;
    // }
    // if (!RegExp(r'^\d{10}$').hasMatch(dropPhone)) {
    //   _showMessage('Please enter a valid 10-digit drop phone number');
    //   return false;
    // }
    return true;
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
        backgroundColor: black,
        // appBar: AppBar(
        //   backgroundColor: const Color(0xFFF4F4FA),
        //   elevation: 0,
        //   foregroundColor: Colors.black,
        //   title: const Text(
        //     'National Details',
        //     style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        //   ),
        // ),
        body: Container(
          color:  const Color(0xFFF2F2F7),
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _locationCard(),
                const SizedBox(height: 10),
                if (pickupLatitude != null &&
                    pickupLongitude != null &&
                    dropLatitude != null &&
                    dropLongitude != null) ...[
                  const SizedBox(height: 6),
                  _locationRouteMap(),
                ],
                // SizedBox(
                //   width: double.infinity,
                //   child: OutlinedButton.icon(
                //     onPressed: _openShipmentDetails,
                //     icon: const Icon(Icons.edit_outlined),
                //     label: const Text('Enter shipment details'),
                //   ),
                // ),
                if (_showInlineShipmentFields) ...[
                  _label('DELIVERY ADDRESS'),
                  _textField(
                    controller: addressController,
                    hintText: 'Full address',
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('PICKUP HOUSE NO'),
                            _textField(
                              controller: pickupHouseNumberController,
                              hintText: 'Pickup House No',
                              onChanged: (value) => pickupHouseNumber = value,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('DROP HOUSE NO'),
                            _textField(
                              controller: houseNumberController,
                              hintText: 'Drop House No',
                              onChanged: (value) => dropHouseNumber = value,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('APPROX. WEIGHT (KG)'),
                            _textField(
                              controller: approximateWeightController,
                              hintText: 'e.g. 2.5',
                              keyboardType: TextInputType.number,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('CITY'),
                            _textField(
                              controller: cityController,
                              hintText: 'City',
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('PICKUP PIN1'),
                            _textField(
                              controller: pickupPinController,
                              hintText: 'Pickup PIN',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              maxLength: 6,
                              onChanged: (value) {
                                pickupPincode = value;
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('DROP PIN'),
                            _textField(
                              controller: pinController,
                              hintText: 'PIN',
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                              ],
                              maxLength: 6,
                              onChanged: (value) {
                                dropPincode = value;
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                
                if (_showLegacyPackageSection) ...[
                  const Text(
                    'Select Your Package',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                
                  const SizedBox(height: 8),
                
                  Row(
                    children: [
                      Expanded(
                        child: _packageTypeCard(
                          title: 'Document',
                          icon: Icons.mail_outline,
                          packageType: 'Document',
                        ),
                      ),
                      const SizedBox(width: 18),
                      Expanded(
                        child: _packageTypeCard(
                          title: 'Non-document',
                          icon: Icons.inventory_2_outlined,
                          packageType: 'Non-document',
                        ),
                      ),
                    ],
                  ),
                ],
                
                if (_showLegacyPackageSection) ...[
                  const SizedBox(height: 22),
                
                  const Text(
                    'Select Package Size',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                
                  const SizedBox(height: 8),
                
                  Wrap(
                    spacing: 8,
                    children: [
                      _packageSizeChip('0 - 500g'),
                      _packageSizeChip('500g - 1kg'),
                      _packageSizeChip('Greater than 1kg'),
                    ],
                  ),
                
                  const SizedBox(height: 18),
                
                  const Text(
                    'Enter Package Details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                
                  const SizedBox(height: 10),
                
                  Row(
                    children: [
                      const SizedBox(
                        width: 190,
                        child: Text(
                          'Number of Total Pieces :',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _textField(
                          controller: piecesController,
                          hintText: '1',
                          keyboardType: TextInputType.number,
                          onChanged: _onPiecesChanged,
                        ),
                      ),
                    ],
                  ),
                
                  const SizedBox(height: 8),
                
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(
                        width: 190,
                        child: Padding(
                          padding: EdgeInsets.only(top: 14),
                          child: Text(
                            'Approximate Weight (KG) :',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _textField(
                              controller: approximateWeightController,
                              hintText: 'e.g., 2.5',
                              keyboardType: TextInputType.number,
                            ),
                            if (selectedPackageSize != 'Greater than 1kg')
                              Padding(
                                padding: const EdgeInsets.only(left: 4, top: 4),
                                child: Text(
                                  '💡 Weight set to ${approximateWeightController.text}kg for this size',
                                  style: const TextStyle(
                                    color: Color(0xFF536078),
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                
                  if (selectedPackageType == 'Non-document') ...[
                    const SizedBox(height: 16),
                    _packageBoxesWidget(),
                  ],
                
                  const SizedBox(height: 28),
                
                  SizedBox(
                    width: double.infinity,
                    height: 57,
                
                    child: ElevatedButton(
                      onPressed: _reviewAndConfirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFC400),
                        foregroundColor: const Color(0xFF101B8F),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'Review & Confirm →',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                  
                ],
              ],
            ),
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: Container(
          color:  const Color(0xFFF2F2F7),
          child: SafeArea(
            minimum: const EdgeInsets.fromLTRB(16, 0, 16, 60),
            child: SizedBox(
              width: double.infinity,
              height: 57,
              child: ElevatedButton(
                onPressed: _openPackageSelection,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFC400),
                  foregroundColor: const Color(0xFF101B8F),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'NEXT →',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Loads the real road route between pickup and drop.
  Future<void> _loadRoadRoute({
    required String routeKey,
    required gmaps.LatLng pickup,
    required gmaps.LatLng drop,
  }) async {
    if (placesKey.isEmpty) return;
    try {
      final response = await Dio().get(
        'https://maps.googleapis.com/maps/api/directions/json',
        queryParameters: {
          'origin': '${pickup.latitude},${pickup.longitude}',
          'destination': '${drop.latitude},${drop.longitude}',
          'mode': 'driving',
          'key': placesKey,
        },
      );
      final data = response.data;
      final routes = data is Map ? data['routes'] : null;
      final overview = routes is List && routes.isNotEmpty
          ? routes.first['overview_polyline']
          : null;
      final encoded = overview is Map ? overview['points']?.toString() : null;
      // Ignore the result if pickup or drop changed while it was loading.
      if (encoded == null ||
          encoded.isEmpty ||
          !mounted ||
          _routeKey != routeKey) {
        return;
      }
      final points = _decodePolyline(encoded);
      setState(() => _routePoints = points);
      await _fitRouteOnMap(pickup, drop);
    } catch (_) {
      // Keep the straight fallback line if directions are unavailable.
    }
  }

  List<gmaps.LatLng> _decodePolyline(String encoded) {
    final points = <gmaps.LatLng>[];
    var index = 0;
    var latitude = 0;
    var longitude = 0;

    int nextDelta() {
      var result = 0;
      var shift = 0;
      int value;
      do {
        value = encoded.codeUnitAt(index++) - 63;
        result |= (value & 0x1f) << shift;
        shift += 5;
      } while (value >= 0x20 && index < encoded.length);
      return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
    }

    while (index < encoded.length) {
      latitude += nextDelta();
      longitude += nextDelta();
      points.add(gmaps.LatLng(latitude / 1e5, longitude / 1e5));
    }
    return points;
  }

  /// Moves the camera so pickup, drop and the whole route are visible.
  Future<void> _fitRouteOnMap(gmaps.LatLng pickup, gmaps.LatLng drop) async {
    final controller = _locationMapController;
    if (controller == null) return;
    final points = [pickup, drop, ..._routePoints];
    final latitudes = points.map((point) => point.latitude);
    final longitudes = points.map((point) => point.longitude);
    final southwest = gmaps.LatLng(
      latitudes.reduce(math.min),
      longitudes.reduce(math.min),
    );
    final northeast = gmaps.LatLng(
      latitudes.reduce(math.max),
      longitudes.reduce(math.max),
    );
    try {
      await controller.animateCamera(
        southwest == northeast
            ? gmaps.CameraUpdate.newLatLngZoom(pickup, 15)
            : gmaps.CameraUpdate.newLatLngBounds(
                gmaps.LatLngBounds(southwest: southwest, northeast: northeast),
                50,
              ),
      );
    } catch (_) {
      // The map may have been removed while the camera was moving.
    }
  }

  Widget _locationRouteMap() {
    final pickup = gmaps.LatLng(pickupLatitude!, pickupLongitude!);
    final drop = gmaps.LatLng(dropLatitude!, dropLongitude!);
    final routeKey =
        '${pickup.latitude},${pickup.longitude}|${drop.latitude},${drop.longitude}';
    if (routeKey != _routeKey) {
      _routeKey = routeKey;
      _routePoints = [];
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_fitRouteOnMap(pickup, drop));
        unawaited(
          _loadRoadRoute(routeKey: routeKey, pickup: pickup, drop: drop),
        );
      });
    }
    return SizedBox(
      width: double.infinity,
      height: 360,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            gmaps.GoogleMap(
              initialCameraPosition: const gmaps.CameraPosition(
                target: gmaps.LatLng(22.5726, 88.3639),
                zoom: 12,
              ),
              gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
              },
              onMapCreated: (controller) {
                _locationMapController = controller;
                unawaited(_fitRouteOnMap(pickup, drop));
              },
              markers: {
                gmaps.Marker(
                  markerId: const gmaps.MarkerId('pickup'),
                  draggable: true,
                  position: pickup,
                  onDragEnd: (location) => unawaited(
                    _updateLocationFromDraggedMarker(
                      pickup: true,
                      location: location,
                    ),
                  ),
                  icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                    gmaps.BitmapDescriptor.hueYellow,
                  ),
                  infoWindow: const gmaps.InfoWindow(title: 'Pickup'),
                ),
                gmaps.Marker(
                  markerId: const gmaps.MarkerId('drop'),
                  draggable: true,
                  position: drop,
                  onDragEnd: (location) => unawaited(
                    _updateLocationFromDraggedMarker(
                      pickup: false,
                      location: location,
                    ),
                  ),
                  icon: gmaps.BitmapDescriptor.defaultMarkerWithHue(
                    gmaps.BitmapDescriptor.hueAzure,
                  ),
                  infoWindow: const gmaps.InfoWindow(title: 'Drop'),
                ),
              },
              polylines: {
                gmaps.Polyline(
                  polylineId: const gmaps.PolylineId('pickup_drop_route'),
                  points: _routePoints.isEmpty ? [pickup, drop] : _routePoints,
                  color: AppColors.primaryMain,
                  width: 5,
                ),
              },
              zoomControlsEnabled: false,
              myLocationButtonEnabled: false,
              mapToolbarEnabled: false,
            ),
            Positioned(
              right: 12,
              bottom: 12,
              child: Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                elevation: 3,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Zoom in',
                      icon: const Icon(Icons.add),
                      onPressed: () => _locationMapController?.animateCamera(
                        gmaps.CameraUpdate.zoomIn(),
                      ),
                    ),
                    const Divider(height: 1),
                    IconButton(
                      tooltip: 'Zoom out',
                      icon: const Icon(Icons.remove),
                      onPressed: () => _locationMapController?.animateCamera(
                        gmaps.CameraUpdate.zoomOut(),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  _buildHeader(BuildContext context) {
        return SizedBox(
      height: 90,
      width: double.infinity,
      child: Container(
        color: blue,
        padding: const EdgeInsets.fromLTRB(20, 25, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(.18),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                ),

                const SizedBox(width: 12),

                const Text(
                  'National Details',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),

        
          ],
        ),
      ),
    );
  }
}

// ==================== Saved Location Dialog ====================

class _SavedLocationDialog extends StatefulWidget {
  const _SavedLocationDialog({required this.title, required this.locations});

  final String title;
  final List<SavedLocation> locations;

  @override
  State<_SavedLocationDialog> createState() => _SavedLocationDialogState();
}

class _SavedLocationDialogState extends State<_SavedLocationDialog> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final locations = widget.locations.where((location) {
      if (query.isEmpty) return true;
      return '${location.name} ${location.mobile} ${location.address} ${location.city} ${location.pincode}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return AlertDialog(
      title: Text(
        widget.title,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SizedBox(
        width: double.maxFinite,
        height: 360,
        child: Column(
          children: [
            TextField(
              autofocus: true,
              onChanged: (value) => setState(() => _query = value),
              decoration: const InputDecoration(
                hintText: 'Search address or city',
                prefixIcon: Icon(Icons.search),
                filled: true,
                fillColor: Color(0xFFF7F8FC),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                  borderSide: BorderSide(color: Color(0xFFE4E7EF)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.all(Radius.circular(14)),
                  borderSide: BorderSide(color: Color(0xFFE4E7EF)),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: locations.isEmpty
                  ? const Center(child: Text('No saved locations found'))
                  : ListView.separated(
                      itemCount: locations.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (_, index) {
                        final location = locations[index];
                        final name = location.name.trim().isEmpty
                            ? 'Saved location'
                            : location.name.trim();
                        final initial = name.substring(0, 1).toUpperCase();
                        return Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => Navigator.pop(context, location),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(
                                  color: const Color(0xFFFFD95A),
                                  width: 1.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x18000000),
                                    blurRadius: 8,
                                    offset: Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: const Color(0xFFF1F3FF),
                                    child: Text(
                                      initial,
                                      style: const TextStyle(
                                        color: Color(0xFF172786),
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 11),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15,
                                          ),
                                        ),
                                        if (location.mobile.trim().isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 4,
                                            ),
                                            child: Text(
                                              location.mobile,
                                              style: const TextStyle(
                                                color: Color(0xFF172786),
                                                fontWeight: FontWeight.w700,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        const SizedBox(height: 6),
                                        Text(
                                          location.address,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF8A8F9C),
                                            fontSize: 12,
                                            height: 1.25,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${location.city}, ${location.pincode}, ${location.state}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: Color(0xFF8A8F9C),
                                            fontSize: 11,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 8),
                                    child: Icon(
                                      Icons.arrow_forward_ios_rounded,
                                      size: 15,
                                      color: Color(0xFF98A0AE),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}
