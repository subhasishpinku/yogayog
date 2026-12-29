import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yogayog/bikescreen/provider/bikescreen_provider.dart';
import 'package:yogayog/choosecourier/choose_courier_intranational_export.dart';
import 'package:yogayog/core/services/bikescreen_service.dart';
import 'package:yogayog/core/services/home_service.dart';
import 'package:yogayog/core/services/national_service.dart';
import 'package:yogayog/dashboard/dashboard_scren.dart';
import 'package:yogayog/internationaldetails/provider/international_details_provider.dart';
import 'package:provider/provider.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/internationaldetails/international_details_package.dart';
import 'package:yogayog/internationaldetails/international_details_address.dart';

String _houseNumberFromAddress(String address) {
  final firstPart = address.split(',').first.trim();
  final match = RegExp(
    r'^(?:house\s*no\.?|h\.?\s*no\.?|flat|plot|#)?\s*([A-Za-z]?\d+[A-Za-z]?(?:[-/]\w+)?)',
    caseSensitive: false,
  ).firstMatch(firstPart);
  return match?.group(1) ?? '';
}

class _PlaceSuggestion {
  const _PlaceSuggestion({required this.placeId, required this.description});
  final String placeId;
  final String description;
}

class _GeoLocation {
  const _GeoLocation({
    required this.address,
    required this.city,
    required this.pincode,
    required this.state,
    this.houseNumber = '',
    this.latitude,
    this.longitude,
    this.country = '',
    this.countryCode = '',
    this.clear = false,
  });
  final String address;
  final String city;
  final String pincode;
  final String state;
  final String houseNumber;
  final double? latitude;
  final double? longitude;
  final String country;
  final String countryCode;
  final bool clear;
}

class _PlaceSearchDialog extends StatefulWidget {
  const _PlaceSearchDialog({
    this.title = 'Choose Drop Location',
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
    required this.initialCity,
    required this.initialPincode,
    required this.initialState,
    this.initialHouseNumber = '',
    required this.initialLatitude,
    required this.initialLongitude,
    required this.searchPlaces,
    required this.getPlaceDetails,
    this.initialCountry = '',
    this.nameController,
    this.phoneController,
    this.nameLabel = 'Pickup Name',
    this.phoneLabel = 'Pickup Phone Number',
  });

  final String title;
  final String initialAddress;
  final String initialCity;
  final String initialPincode;
  final String initialState;
  final String initialHouseNumber;
  final double? initialLatitude;
  final double? initialLongitude;
  final Future<List<_PlaceSuggestion>> Function(String) searchPlaces;
  final Future<_GeoLocation> Function(String) getPlaceDetails;
  final String initialCountry;
  final TextEditingController? nameController;
  final TextEditingController? phoneController;
  final String nameLabel;
  final String phoneLabel;

  @override
  State<_PickupEditDialog> createState() => _PickupEditDialogState();
}

class _PickupEditDialogState extends State<_PickupEditDialog> {
  late final TextEditingController _addressController;
  late final TextEditingController _cityController;
  late final TextEditingController _pincodeController;
  late final TextEditingController _stateController;
  late final TextEditingController _houseNumberController;
  late final TextEditingController _countryController;
  late final TextEditingController _latitudeController;
  late final TextEditingController _longitudeController;
  Timer? _debounce;
  List<_PlaceSuggestion> _suggestions = [];
  String? _error;
  double? _latitude;
  double? _longitude;
  String _country = '';
  String _countryCode = '';

  @override
  void initState() {
    super.initState();
    _addressController = TextEditingController(text: widget.initialAddress);
    _cityController = TextEditingController(text: widget.initialCity);
    _pincodeController = TextEditingController(text: widget.initialPincode);
    _stateController = TextEditingController(text: widget.initialState);
    _houseNumberController = TextEditingController(
      text: widget.initialHouseNumber,
    );
    _countryController = TextEditingController(
      text: widget.initialCountry.isEmpty ? 'India' : widget.initialCountry,
    );
    _latitude = widget.initialLatitude;
    _longitude = widget.initialLongitude;
    _country = widget.initialCountry;
    _latitudeController = TextEditingController(
      text: _latitude?.toString() ?? '',
    );
    _longitudeController = TextEditingController(
      text: _longitude?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _addressController.dispose();
    _cityController.dispose();
    _pincodeController.dispose();
    _stateController.dispose();
    _houseNumberController.dispose();
    _countryController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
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
        _cityController.text = location.city;
        _pincodeController.text = location.pincode;
        _stateController.text = location.state;
        _latitude = location.latitude;
        _longitude = location.longitude;
        _country = location.country;
        _countryController.text = location.country;
        _countryCode = location.countryCode;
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
            if (widget.nameController != null)
              _field(widget.nameController!, widget.nameLabel),
            if (widget.phoneController != null)
              _field(
                widget.phoneController!,
                widget.phoneLabel,
                type: TextInputType.phone,
              ),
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
            _field(_houseNumberController, 'House No.'),
            _field(_pincodeController, 'Pincode', type: TextInputType.number),
            _field(_stateController, 'State'),
            _field(
              _countryController,
              'Country',
              onChanged: (value) => _country = value,
            ),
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
              city: _cityController.text.trim(),
              pincode: _pincodeController.text.trim(),
              state: _stateController.text.trim(),
              houseNumber: _houseNumberController.text.trim(),
              latitude: _latitude,
              longitude: _longitude,
              country: _country,
              countryCode: _countryCode,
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

class InternationalDetails extends StatefulWidget {
  const InternationalDetails({
    super.key,
    this.initialOrderPayload,
    this.openDropDetailsOnLoad = false,
  });

  final Map<String, dynamic>? initialOrderPayload;
  final bool openDropDetailsOnLoad;

  @override
  State<InternationalDetails> createState() => _InternationalDetailsState();
}

class _InternationalDetailsState extends State<InternationalDetails> {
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
  final pickupMobileController = TextEditingController();
  final addressController = TextEditingController();
  final pickupHouseNumberController = TextEditingController();
  final deliveryHouseNumberController = TextEditingController();
  final countryController = TextEditingController(text: '');
  final cityController = TextEditingController();
  final pickupPinController = TextEditingController();
  final pinController = TextEditingController();
  final piecesController = TextEditingController(text: '1');
  final approximateWeightController = TextEditingController(text: '0.5');

  final List<PackageBox> packageBoxes = [];

  String pickupAddress = 'Fetching current location...';
  String pickupCity = '';
  String pickupPincode = '';
  String pickupState = '';
  String pickupHouseNumber = '';
  double? pickupLatitude;
  double? pickupLongitude;
  bool _hasInitialPickupAddress = false;

  String dropAddress = 'Tap to add destination';
  String dropCity = '';
  String dropPincode = '';
  String dropState = '';
  String dropHouseNumber = '';
  double? dropLatitude;
  double? dropLongitude;
  gmaps.GoogleMapController? _routeMapController;
  List<gmaps.LatLng> _routePoints = [];
  String? _routeKey;

  @override
  void initState() {
    super.initState();
    _applyInitialOrderPayload();
    _loadSavedProfileContact();
    _loadCurrentPickupLocation();
    if (widget.openDropDetailsOnLoad) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_openDropDetailsSheet());
      });
    }
  }

  void _applyInitialOrderPayload() {
    final payload = widget.initialOrderPayload;
    if (payload == null) return;

    String value(Map<String, dynamic> data, String key) =>
        data[key]?.toString().trim() ?? '';
    Map<String, dynamic> location(String key) {
      final data = payload[key];
      return data is Map ? Map<String, dynamic>.from(data) : {};
    }

    final pickup = location('pickup');
    final drop = location('drop');
    final pickupPinValue = value(pickup, 'pincode').isNotEmpty
        ? value(pickup, 'pincode')
        : value(pickup, 'pin');
    final dropPinValue = value(drop, 'pincode').isNotEmpty
        ? value(drop, 'pincode')
        : value(drop, 'pin');

    if (value(pickup, 'address').isNotEmpty) {
      _hasInitialPickupAddress = true;
      pickupAddress = value(pickup, 'address');
      pickupCity = value(pickup, 'city');
      pickupPincode = pickupPinValue;
      pickupState = value(pickup, 'state');
      pickupHouseNumber = value(pickup, 'house_no').isNotEmpty
          ? value(pickup, 'house_no')
          : value(pickup, 'house_numb');
      pickupNameController.text = value(pickup, 'name');
      pickupMobileController.text = value(pickup, 'mobile');
      pickupPinController.text = pickupPinValue;
      pickupHouseNumberController.text = pickupHouseNumber;
      pickupLatitude = double.tryParse(value(pickup, 'lat'));
      pickupLongitude = double.tryParse(value(pickup, 'lng'));
    }

    if (value(drop, 'address').isNotEmpty) {
      dropAddress = value(drop, 'address');
      dropCity = value(drop, 'city');
      dropPincode = dropPinValue;
      dropState = value(drop, 'state');
      dropHouseNumber = value(drop, 'house_no').isNotEmpty
          ? value(drop, 'house_no')
          : value(drop, 'house_numb');
      receiverNameController.text = value(drop, 'name');
      mobileController.text = value(drop, 'mobile');
      pinController.text = dropPinValue;
      deliveryHouseNumberController.text = dropHouseNumber;
      addressController.text = dropAddress;
      cityController.text = dropCity;
      countryController.text = value(drop, 'country');
      dropLatitude = double.tryParse(value(drop, 'lat'));
      dropLongitude = double.tryParse(value(drop, 'lng'));
    }
  }

  Future<void> _loadSavedProfileContact() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      if (pickupNameController.text.trim().isEmpty) {
        pickupNameController.text =
            preferences.getString(HomeService.profileNameKey) ?? '';
      }
      if (pickupMobileController.text.trim().isEmpty) {
        pickupMobileController.text =
            preferences.getString(HomeService.profileMobileKey) ?? '';
      }
    });
  }

  @override
  void dispose() {
    receiverNameController.dispose();
    mobileController.dispose();
    pickupNameController.dispose();
    pickupMobileController.dispose();
    addressController.dispose();
    pickupHouseNumberController.dispose();
    deliveryHouseNumberController.dispose();
    countryController.dispose();
    cityController.dispose();
    pickupPinController.dispose();
    pinController.dispose();
    piecesController.dispose();
    approximateWeightController.dispose();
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
      queryParameters: {'input': query.trim(), 'key': placesKey},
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
              .where((item) {
                final description = item['description']?.toString() ?? '';
                return !description.toLowerCase().contains('india');
              })
              .map(
                (item) => _PlaceSuggestion(
                  placeId: item['place_id']?.toString() ?? '',
                  description: item['description']?.toString() ?? '',
                ),
              )
              .toList()
        : [];
  }

  Future<List<_PlaceSuggestion>> _searchPickupPlaces(String query) async {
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
        'fields': 'formatted_address,address_components,geometry',
        'key': placesKey,
      },
    );
    final data = response.data;
    final result = data is Map ? data['result'] : null;
    if (data is! Map || data['status'] != 'OK' || result is! Map) {
      throw Exception('Unable to load place');
    }
    String component(String type, {bool shortName = false}) {
      final components = result['address_components'];
      if (components is! List) return '';
      for (final item in components.whereType<Map>()) {
        final types = item['types'];
        if (types is List && types.contains(type))
          return item[shortName ? 'short_name' : 'long_name']?.toString() ?? '';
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
      city: component('locality').isNotEmpty
          ? component('locality')
          : component('administrative_area_level_2'),
      pincode: component('postal_code'),
      state: component('administrative_area_level_1'),
      latitude: location is Map ? coordinate(location['lat']) : null,
      longitude: location is Map ? coordinate(location['lng']) : null,
      country: component('country'),
      countryCode: component('country', shortName: true),
    );
  }

  // ==================== Pickup Location ====================

  Future<void> _loadCurrentPickupLocation() async {
    if (_hasInitialPickupAddress) return;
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

  Future<bool> _isAllowedMapCountry(
    gmaps.LatLng location, {
    required bool pickup,
  }) async {
    try {
      final places = await placemarkFromCoordinates(
        location.latitude,
        location.longitude,
      );
      if (places.isEmpty) return false;
      final place = places.first;
      final countryCode = place.isoCountryCode?.trim().toUpperCase();
      final country = place.country?.trim().toLowerCase() ?? '';
      final isIndia = countryCode == 'IN' || country == 'india';
      return pickup ? isIndia : !isIndia;
    } catch (_) {
      return false;
    }
  }

  Future<void> _pickLocationFromMap({required bool pickup}) async {
    final initial = pickup
        ? const gmaps.LatLng(22.5726, 88.3639) // Kolkata, India
        : const gmaps.LatLng(51.5074, -0.1278); // London, outside India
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
              height: 420,
              child: gmaps.GoogleMap(
                initialCameraPosition: gmaps.CameraPosition(
                  target: initial,
                  zoom: 15,
                ),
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
                        final allowed = await _isAllowedMapCountry(
                          marker!,
                          pickup: pickup,
                        );
                        if (!allowed) {
                          _showMessage(
                            pickup
                                ? 'Pickup location must be within India'
                                : 'Drop location must be outside India',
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
      final houseNumber = _houseNumberFromAddress(fullAddress);

      setState(() {
        if (pickup) {
          pickupAddress = fullAddress;
          pickupCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          pickupState = place?.administrativeArea ?? '';
          pickupPincode = pincode;
          pickupPinController.text = pincode;
          pickupHouseNumber = houseNumber;
          pickupHouseNumberController.text = houseNumber;
          pickupLatitude = selected.latitude;
          pickupLongitude = selected.longitude;
        } else {
          dropAddress = fullAddress;
          dropCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          dropState = place?.administrativeArea ?? '';
          dropPincode = pincode;
          pinController.text = pincode;
          dropHouseNumber = houseNumber;
          deliveryHouseNumberController.text = houseNumber;
          addressController.text = fullAddress;
          cityController.text = dropCity;
          countryController.text = _countryFromAddress(
            place?.country ?? '',
            fullAddress,
          );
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
    if (!await _isAllowedMapCountry(location, pickup: pickup)) {
      _showMessage(
        pickup
            ? 'Pickup location must be within India'
            : 'Drop location must be outside India',
      );
      return;
    }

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
      final houseNumber = _houseNumberFromAddress(fullAddress);
      final pincode = place?.postalCode ?? '';

      setState(() {
        if (pickup) {
          pickupAddress = fullAddress;
          pickupCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          pickupState = place?.administrativeArea ?? '';
          pickupPincode = pincode;
          pickupPinController.text = pincode;
          pickupHouseNumber = houseNumber;
          pickupHouseNumberController.text = houseNumber;
          pickupLatitude = location.latitude;
          pickupLongitude = location.longitude;
        } else {
          dropAddress = fullAddress;
          dropCity = place?.locality ?? place?.subAdministrativeArea ?? '';
          dropState = place?.administrativeArea ?? '';
          dropPincode = pincode;
          pinController.text = pincode;
          dropHouseNumber = houseNumber;
          deliveryHouseNumberController.text = houseNumber;
          addressController.text = fullAddress;
          cityController.text = dropCity;
          countryController.text = _countryFromAddress(
            place?.country ?? '',
            fullAddress,
          );
          dropLatitude = location.latitude;
          dropLongitude = location.longitude;
        }
      });
    } catch (_) {
      _showMessage('Unable to update address from map marker');
    }
  }

  Future<void> _editPickup() async {
    final result = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PickupEditDialog(
        initialAddress: pickupAddress,
        initialCity: pickupCity,
        initialPincode: pickupPincode,
        initialState: pickupState,
        initialHouseNumber: pickupHouseNumber,
        initialLatitude: pickupLatitude,
        initialLongitude: pickupLongitude,
        initialCountry: 'India',
        searchPlaces: _searchPickupPlaces,
        getPlaceDetails: _getPlaceDetails,
        nameController: pickupNameController,
        phoneController: pickupMobileController,
      ),
    );
    if (result == null || !mounted) return;
    if (result.clear) {
      setState(() {
        pickupAddress = '';
        pickupCity = '';
        pickupPincode = '';
        pickupPinController.clear();
        pickupState = '';
        pickupHouseNumber = '';
        pickupHouseNumberController.clear();
        pickupLatitude = null;
        pickupLongitude = null;
      });
      return;
    }
    setState(() {
      pickupAddress = result.address;
      pickupCity = result.city;
      pickupPincode = result.pincode;
      pickupPinController.text = pickupPincode;
      pickupState = result.state;
      pickupHouseNumber = result.houseNumber;
      pickupHouseNumberController.text = pickupHouseNumber;
      pickupLatitude = result.latitude;
      pickupLongitude = result.longitude;
    });
    await _saveLocation(
      name: pickupNameController.text.trim(),
      mobile: pickupMobileController.text.trim(),
      address: result.address,
      city: result.city,
      pincode: result.pincode,
      state: result.state,
      latitude: result.latitude,
      longitude: result.longitude,
      flag: 'pick',
      houseNumber: result.houseNumber,
    );
  }

  Future<void> _openPickupSearchDialog({bool openAddressDetails = true}) async {
    if (placesKey.isEmpty) {
      _showMessage('Google Places API key is not configured');
      return;
    }
    final selected = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PlaceSearchDialog(
        title: 'Choose Pickup Location',
        searchPlaces: _searchPickupPlaces,
        getPlaceDetails: _getPlaceDetails,
      ),
    );
    if (selected == null || !mounted) return;
    final houseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    setState(() {
      pickupAddress = selected.address;
      pickupCity = selected.city;
      pickupPincode = selected.pincode;
      pickupPinController.text = selected.pincode;
      pickupState = selected.state;
      pickupHouseNumber = houseNumber;
      pickupHouseNumberController.text = houseNumber;
      pickupLatitude = selected.latitude;
      pickupLongitude = selected.longitude;
    });
    if (openAddressDetails) await _openAddressDetailsIfReady();
  }

  Future<void> _openPickupDetailsSheet() async {
    final addressController = TextEditingController(text: pickupAddress);
    final cityController = TextEditingController(text: pickupCity);
    final stateController = TextEditingController(text: pickupState);
    final countryController = TextEditingController(text: 'India');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Container(
            padding: EdgeInsets.fromLTRB(
              12,
              10,
              12,
              14 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF8F7FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom -
                    24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD8D8DE),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Pickup details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressController,
                    readOnly: true,
                    onTap: () async {
                      await _openPickupSearchDialog(openAddressDetails: false);
                      if (!mounted) return;
                      setSheetState(() {
                        addressController.text = pickupAddress;
                        cityController.text = pickupCity;
                        stateController.text = pickupState;
                        pickupHouseNumberController.text = pickupHouseNumber;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Pickup full address',
                      suffixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE1E1E6)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          controller: pickupPinController,
                          hintText: 'Pickup PIN',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _textField(
                          controller: pickupHouseNumberController,
                          hintText: 'Pickup house no.',
                          onChanged: (value) => pickupHouseNumber = value,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _textField(
                    controller: pickupNameController,
                    hintText: 'Pickup name',
                  ),
                  const SizedBox(height: 8),
                  _textField(
                    controller: pickupMobileController,
                    hintText: 'Pickup mobile number',
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 10,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          controller: cityController,
                          hintText: 'City',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _textField(
                          controller: stateController,
                          hintText: 'State',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _textField(
                    controller: countryController,
                    hintText: 'Country',
                  ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (pickupAddress.trim().isEmpty ||
                            pickupAddress == 'Fetching current location...') {
                          _showMessage('Please select pickup address');
                          return;
                        }
                        if (pickupHouseNumberController.text.trim().isEmpty) {
                          _showMessage('Please enter pickup house number');
                          return;
                        }
                        if (!RegExp(
                          r'^\d{10}$',
                        ).hasMatch(pickupMobileController.text.trim())) {
                          _showMessage(
                            'Please enter a valid 10-digit pickup phone number',
                          );
                          return;
                        }
                        final houseNumber = pickupHouseNumberController.text
                            .trim();
                        final city = cityController.text.trim();
                        final state = stateController.text.trim();
                        final pincode = pickupPinController.text.trim();
                        setState(() {
                          pickupHouseNumber = houseNumber;
                          pickupCity = city;
                          pickupState = state;
                          pickupPincode = pincode;
                        });
                        await _saveLocation(
                          name: pickupNameController.text.trim(),
                          mobile: pickupMobileController.text.trim(),
                          address: pickupAddress,
                          city: city,
                          pincode: pincode,
                          state: state,
                          latitude: pickupLatitude,
                          longitude: pickupLongitude,
                          flag: 'pick',
                          houseNumber: houseNumber,
                        );
                        if (!mounted) return;
                        Navigator.pop(sheetContext);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
    );
  }

  Future<void> _openSavedLocations() async {
    final provider = context.read<BikescreenProvider>();
    await provider.loadLocations(serviceId: 7);
    if (!mounted) return;
    if (provider.errorMessage != null && provider.locations.isEmpty) {
      _showMessage(provider.errorMessage!);
      return;
    }
    // A pickup location is valid only when its country identifies India.
    final pickupLocations = provider.locations.where((location) {
      final country = location.country.trim().toLowerCase().replaceAll(
        RegExp(r'[^a-z]'),
        '',
      );
      final locationText =
          '${location.country} ${location.state} ${location.city} ${location.address}'
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z]'), '');
      const foreignCountryTokens = <String>{
        'unitedkingdom',
        'uk',
        'england',
        'london',
        'unitedstates',
        'usa',
        'canada',
        'australia',
        'newzealand',
        'france',
        'germany',
        'italy',
        'spain',
        'singapore',
        'malaysia',
        'uae',
        'dubai',
        'qatar',
        'saudiarabia',
        'japan',
        'china',
        'bangladesh',
        'nepal',
        'bhutan',
        'srilanka',
        'pakistan',
      };
      if (foreignCountryTokens.any((token) => locationText.contains(token))) {
        return false;
      }
      return country == 'india' || country == 'in' || country == 'ind';
    }).toList();
    debugPrint('pickupLocations count: ${pickupLocations.length}');
    for (final location in pickupLocations) {
      debugPrint(
        'pickupLocation: id=${location.id}, name=${location.name}, '
        'country=${location.country}, address=${location.address}, '
        'city=${location.city}, pincode=${location.pincode}, '
        'latitude=${location.latitude}, longitude=${location.longitude}',
      );
    }
    if (pickupLocations.isEmpty) {
      _showMessage('No saved pickup locations found in India');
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
    setState(() {
      pickupNameController.text = selected.name;
      pickupMobileController.text = selected.mobile;
      pickupAddress = selected.address;
      pickupCity = selected.city;
      pickupPincode = selected.pincode;
      pickupPinController.text = pickupPincode;
      pickupState = selected.state;
      pickupLatitude = selected.latitude;
      pickupLongitude = selected.longitude;
      pickupHouseNumber = selected.houseNumber;
      pickupHouseNumberController.text = pickupHouseNumber;
    });
  }

  Future<void> _openSavedDropLocations() async {
    if (!_validateDropContact()) return;
    final provider = context.read<BikescreenProvider>();
    await provider.loadLocations(serviceId: 9);
    if (!mounted) return;
    if (provider.errorMessage != null && provider.locations.isEmpty) {
      _showMessage(provider.errorMessage!);
      return;
    }
    final nonIndiaDropLocations = provider.locations.where((location) {
      final country = location.country.trim().toLowerCase().replaceAll(
        RegExp(r'[^a-z]'),
        '',
      );
      final inferredCountry = _countryFromAddress(
        location.country,
        location.address,
      ).toLowerCase().replaceAll(RegExp(r'[^a-z]'), '');
      final locationText =
          '${location.state} ${location.city} ${location.address}'
              .toLowerCase()
              .replaceAll(RegExp(r'[^a-z]'), '');
      const indianStateTokens = <String>{
        'andhrapradesh',
        'arunachalpradesh',
        'assam',
        'bihar',
        'chhattisgarh',
        'goa',
        'gujarat',
        'haryana',
        'himachalpradesh',
        'jharkhand',
        'karnataka',
        'kerala',
        'madhyapradesh',
        'maharashtra',
        'manipur',
        'meghalaya',
        'mizoram',
        'nagaland',
        'odisha',
        'punjab',
        'rajasthan',
        'sikkim',
        'tamilnadu',
        'telangana',
        'tripura',
        'uttarpradesh',
        'uttarakhand',
        'westbengal',
        'andamannicobarislands',
        'chandigarh',
        'dadraandnagarhavelianddamananddiu',
        'delhi',
        'jammuandkashmir',
        'ladakh',
        'lakshadweep',
        'puducherry',
      };
      if (locationText.contains('india') ||
          indianStateTokens.any((token) => locationText.contains(token))) {
        return false;
      }
      return country != 'india' &&
          country != 'in' &&
          country != 'ind' &&
          inferredCountry != 'india' &&
          inferredCountry != 'in' &&
          inferredCountry != 'ind';
    }).toList();
    if (nonIndiaDropLocations.isEmpty) {
      _showMessage('No saved drop locations found outside India');
      return;
    }
    final selected = await showDialog<SavedLocation>(
      context: context,
      builder: (_) => _SavedLocationDialog(
        title: 'Select Drop Location',
        locations: nonIndiaDropLocations,
      ),
    );
    if (selected == null || !mounted) return;
    final houseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    setState(() {
      receiverNameController.text = selected.name;
      mobileController.text = selected.mobile;
      dropAddress = selected.address;
      dropCity = selected.city;
      dropPincode = selected.pincode;
      dropState = selected.state;
      dropHouseNumber = houseNumber;
      deliveryHouseNumberController.text = houseNumber;
      dropLatitude = selected.latitude;
      dropLongitude = selected.longitude;
      addressController.text = dropAddress;
      cityController.text = dropCity;
      pinController.text = dropPincode;
      countryController.text = _countryFromAddress(
        selected.country,
        selected.address,
      );
    });
    await _openAddressDetailsIfReady();
    if (!mounted) return;
    if (pickupAddress.trim().isEmpty ||
        pickupAddress == 'Fetching current location...' ||
        pickupAddress == 'Tap to add pickup location') {
      _showMessage('Please select a full pickup address first');
      return;
    }
    await _openPackageDetails(reviewOnSave: true);
  }

  // ==================== Drop Location ====================

  Future<void> _openDropSearchDialog({bool openAddressDetails = true}) async {
    if (!_validateDropContact()) return;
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
    final houseNumber = selected.houseNumber.trim().isNotEmpty
        ? selected.houseNumber.trim()
        : _houseNumberFromAddress(selected.address);
    setState(() {
      dropAddress = selected.address;
      dropCity = selected.city;
      dropPincode = selected.pincode;
      dropState = selected.state;
      dropHouseNumber = houseNumber;
      deliveryHouseNumberController.text = houseNumber;
      dropLatitude = selected.latitude;
      dropLongitude = selected.longitude;
      addressController.text = dropAddress;
      cityController.text = dropCity;
      pinController.text = dropPincode;
      countryController.text = _countryFromAddress(
        selected.country,
        selected.address,
      );
    });
    if (openAddressDetails) await _openAddressDetailsIfReady();
    await _saveLocation(
      name: receiverNameController.text.trim(),
      mobile: mobileController.text.trim(),
      address: selected.address,
      city: selected.city,
      pincode: selected.pincode,
      state: selected.state,
      latitude: selected.latitude,
      longitude: selected.longitude,
      flag: 'drop',
      country: _countryFromAddress(selected.country, selected.address),
      countryCode: selected.countryCode,
    );
  }

  Future<void> _openDropDetailsSheet() async {
    if (deliveryHouseNumberController.text.trim().isEmpty &&
        dropAddress.trim().isNotEmpty &&
        dropAddress != 'Tap to add destination') {
      dropHouseNumber = _houseNumberFromAddress(dropAddress);
      deliveryHouseNumberController.text = dropHouseNumber;
    }
    final stateSheetController = TextEditingController(text: dropState);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          child: Container(
            padding: EdgeInsets.fromLTRB(
              12,
              10,
              12,
              14 + MediaQuery.viewInsetsOf(context).bottom,
            ),
            decoration: const BoxDecoration(
              color: Color(0xFFF8F7FC),
              borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight:
                    MediaQuery.sizeOf(context).height -
                    MediaQuery.viewInsetsOf(context).bottom -
                    24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.only(
                        bottom: MediaQuery.viewInsetsOf(context).bottom + 24,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD8D8DE),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Drop details',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: addressController,
                    readOnly: true,
                    onTap: () async {
                      await _openDropSearchDialog(openAddressDetails: false);
                      if (!mounted) return;
                      setSheetState(() {
                        stateSheetController.text = dropState;
                      });
                    },
                    decoration: InputDecoration(
                      hintText: 'Search drop location',
                      suffixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFE1E1E6)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          controller: pinController,
                          hintText: 'Drop PIN',
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _textField(
                          controller: deliveryHouseNumberController,
                          hintText: 'Drop House No',
                          onChanged: (value) => dropHouseNumber = value,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _textField(
                    controller: receiverNameController,
                    hintText: 'Drop name',
                  ),
                  const SizedBox(height: 8),
                  _textField(
                    controller: mobileController,
                    hintText: 'Drop phone',
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 10,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _textField(
                          controller: cityController,
                          hintText: 'City',
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _textField(
                          controller: stateSheetController,
                          hintText: 'State',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _textField(
                    controller: countryController,
                    hintText: 'Country',
                  ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton(
                      onPressed: () async {
                        if (dropAddress.trim().isEmpty ||
                            dropAddress == 'Tap to add destination') {
                          _showMessage('Please select drop address');
                          return;
                        }
                        if (deliveryHouseNumberController.text.trim().isEmpty) {
                          _showMessage('Please enter drop house number');
                          return;
                        }
                        if (!RegExp(
                          r'^\d{10}$',
                        ).hasMatch(mobileController.text.trim())) {
                          _showMessage(
                            'Please enter a valid 10-digit drop phone number',
                          );
                          return;
                        }
                        final houseNumber = deliveryHouseNumberController.text
                            .trim();
                        final city = cityController.text.trim();
                        final state = stateSheetController.text.trim();
                        final pincode = pinController.text.trim();
                        final country = countryController.text.trim();
                        setState(() {
                          dropHouseNumber = houseNumber;
                          dropCity = city;
                          dropState = state;
                          dropPincode = pincode;
                        });
                        await _saveLocation(
                          name: receiverNameController.text.trim(),
                          mobile: mobileController.text.trim(),
                          address: dropAddress,
                          city: city,
                          pincode: pincode,
                          state: state,
                          latitude: dropLatitude,
                          longitude: dropLongitude,
                          flag: 'drop',
                          country: country,
                          houseNumber: houseNumber,
                        );
                        if (!mounted) return;
                        Navigator.pop(sheetContext);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.black,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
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
    );
  }

  Future<void> _editDrop() async {
    if (!_validateDropContact()) return;
    final selected = await showDialog<_GeoLocation>(
      context: context,
      builder: (_) => _PickupEditDialog(
        title: 'Edit Drop Location',
        initialAddress: dropAddress,
        initialCity: dropCity,
        initialPincode: dropPincode,
        initialState: dropState,
        initialHouseNumber: dropHouseNumber,
        initialLatitude: dropLatitude,
        initialLongitude: dropLongitude,
        initialCountry: countryController.text,
        searchPlaces: _searchPlaces,
        getPlaceDetails: _getPlaceDetails,
        nameController: receiverNameController,
        phoneController: mobileController,
        nameLabel: 'Drop Name',
        phoneLabel: 'Drop Phone Number',
      ),
    );
    if (selected == null || !mounted) return;
    if (selected.clear) {
      setState(() {
        dropAddress = 'Tap to add destination';
        dropCity = '';
        dropPincode = '';
        dropState = '';
        dropHouseNumber = '';
        dropLatitude = null;
        dropLongitude = null;
        addressController.clear();
        cityController.clear();
        pinController.clear();
        deliveryHouseNumberController.clear();
        countryController.clear();
      });
      return;
    }
    setState(() {
      dropAddress = selected.address;
      dropCity = selected.city;
      dropPincode = selected.pincode;
      dropState = selected.state;
      dropHouseNumber = selected.houseNumber;
      deliveryHouseNumberController.text = dropHouseNumber;
      dropLatitude = selected.latitude;
      dropLongitude = selected.longitude;
      addressController.text = dropAddress;
      cityController.text = dropCity;
      pinController.text = dropPincode;
      countryController.text = _countryFromAddress(
        selected.country,
        selected.address,
      );
    });
  }

  // ==================== Helper Methods ====================

  String _countryFromAddress(String country, String address) {
    final parts = address
        .split(',')
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .toList();
    if (parts.length > 1) return parts.last;
    if (country.trim().isNotEmpty) return country.trim();
    return parts.isNotEmpty ? parts.first : '';
  }

  Future<void> _saveLocation({
    required String name,
    required String mobile,
    required String address,
    required String city,
    required String pincode,
    required String state,
    required double? latitude,
    required double? longitude,
    required String flag,
    String country = 'India',
    String countryCode = 'IN',
    String houseNumber = '',
  }) async {
    if (houseNumber.trim().isEmpty) {
      _showMessage(
        'Please enter ${flag == 'pick' ? 'pickup' : 'drop'} housing no. first',
      );
      return;
    }
    final payload = {
      'name': name,
      'mobile': mobile,
      'service_id': 9,
      'house_numb': houseNumber,
      'street': address,
      'city': city,
      'district': city,
      'state': state,
      'pin': pincode,
      'country': country,
      'country_cde': countryCode,
      'lat': latitude,
      'lon': longitude,
      'flag': flag,
    };
    final provider = context.read<BikescreenProvider>();
    final bool saved;
    if (flag == 'pick') {
      saved = await provider.savePickupLocation(payload: payload);
    } else {
      saved = await provider.saveDropLocation(payload: payload);
    }
    if (!mounted) return;
    _showMessage(
      saved
          ? '${flag == 'pick' ? 'Pickup' : 'Drop'} location saved successfully'
          : context.read<BikescreenProvider>().errorMessage ??
                'Unable to save location',
    );
  }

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

  void _onPiecesChanged(String value) {
    if (selectedPackageType != 'Non-document') return;
    final count = int.tryParse(value) ?? 0;
    setState(() {
      _syncPackageBoxes(count);
    });
  }

  Future<bool> _openPackageDetails({bool reviewOnSave = false}) async {
    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => InternationalDetailsPackage(
          type: selectedPackageType,
          size: selectedPackageSize,
          pieces: piecesController.text,
          weight: approximateWeightController.text,
          boxes: packageBoxes
              .map(
                (box) => <String, dynamic>{
                  'length': box.lengthController.text,
                  'breadth': box.breadthController.text,
                  'height': box.heightController.text,
                },
              )
              .toList(),
          onReviewAndConfirm: reviewOnSave
              ? (result, packageContext) async {
                  _applyPackageResult(result);
                  await _reviewAndConfirm(reviewContext: packageContext);
                }
              : null,
        ),
      ),
    );
    if (!mounted || result == null) return false;
    _applyPackageResult(result);
    return true;
  }

  void _applyPackageResult(Map<String, dynamic> result) {
    setState(() {
      selectedPackageType = result['packageType'] ?? selectedPackageType;
      selectedPackageSize = result['packageSize'] ?? selectedPackageSize;
      piecesController.text = result['pieces'] ?? piecesController.text;
      approximateWeightController.text =
          result['weight'] ?? approximateWeightController.text;
      for (final box in packageBoxes) {
        box.dispose();
      }
      packageBoxes.clear();
      final boxes = result['boxes'];
      if (boxes is List) {
        for (final item in boxes) {
          if (item is! Map) continue;
          final box = PackageBox();
          box.lengthController.text = item['length']?.toString() ?? '';
          box.breadthController.text = item['breadth']?.toString() ?? '';
          box.heightController.text = item['height']?.toString() ?? '';
          packageBoxes.add(box);
        }
      }
      if (selectedPackageType == 'Non-document') {
        _syncPackageBoxes(int.tryParse(piecesController.text) ?? 1);
      }
    });
  }

  Future<bool> _openAddressDetails() async {
    final result = await Navigator.push<Map<String, String>>(
      context,
      MaterialPageRoute(
        builder: (_) => InternationalDetailsAddress(
          address: addressController.text,
          pickupHouse: pickupHouseNumberController.text,
          dropHouse: deliveryHouseNumberController.text,
          weight: approximateWeightController.text,
          country: countryController.text,
          city: cityController.text,
          pickupPin: pickupPinController.text,
          dropPin: pinController.text,
        ),
      ),
    );
    if (!mounted || result == null) return false;
    setState(() {
      addressController.text = result['address'] ?? addressController.text;
      pickupHouseNumberController.text =
          result['pickupHouse'] ?? pickupHouseNumberController.text;
      deliveryHouseNumberController.text =
          result['dropHouse'] ?? deliveryHouseNumberController.text;
      approximateWeightController.text =
          result['weight'] ?? approximateWeightController.text;
      countryController.text = result['country'] ?? countryController.text;
      cityController.text = result['city'] ?? cityController.text;
      pickupPinController.text =
          result['pickupPin'] ?? pickupPinController.text;
      pinController.text = result['dropPin'] ?? pinController.text;
      pickupHouseNumber = pickupHouseNumberController.text;
      dropHouseNumber = deliveryHouseNumberController.text;
    });
    return true;
  }

  Future<void> _openAddressDetailsIfReady() async {
    if (pickupAddress.trim().isEmpty ||
        pickupAddress == 'Fetching current location...' ||
        dropAddress.trim().isEmpty ||
        dropAddress == 'Tap to add destination') {
      return;
    }
    // await _openAddressDetails();
  }

  Future<void> _openAddressDetailsAndPackage() async {
    if (!await _openAddressDetails() || !mounted) return;
    await _openPackageDetails(reviewOnSave: true);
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
      padding: const EdgeInsets.only(left: 20, top: 12, bottom: 6),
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
    Key? key,
    TextInputType? keyboardType,
    ValueChanged<String>? onChanged,
    bool readOnly = false,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
  }) {
    return TextField(
      key: key,
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      onChanged: onChanged,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      style: const TextStyle(color: Color(0xFF536078), fontSize: 16),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(color: Color(0xFF536078), fontSize: 16),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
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
        _internationalLocationCard(pickup: true),
        const SizedBox(height: 8),
        _internationalLocationCard(pickup: false),
      ],
    );
  }

  Widget _internationalLocationCard({required bool pickup}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Column(
        children: [
          _internationalLocationHeader(pickup: pickup),
          const SizedBox(height: 6),
          _locationRow(
            pickup ? 'PICKUP' : 'DROP',
            pickup ? pickupAddress : dropAddress,
            pickup ? pickupCity : dropCity,
            pickup ? pickupPincode : dropPincode,
            pickup,
            pickup ? _openPickupDetailsSheet : _openDropDetailsSheet,
            onEdit: pickup ? _editPickup : _editDrop,
          ),
        ],
      ),
    );
  }

  Widget _internationalLocationHeader({required bool pickup}) {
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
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
          const SizedBox(height: 2),
          _contactFields(
            nameController: pickupNameController,
            mobileController: pickupMobileController,
            nameHint: 'Pickup name',
            mobileHint: 'Pickup mobile number',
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
            child: Divider(height: 5),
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
          _contactFields(
            nameController: receiverNameController,
            mobileController: mobileController,
            nameHint: 'Drop name',
            mobileHint: 'Drop mobile number',
          ),
          const SizedBox(height: 10),
          _locationRow(
            'DROP',
            dropAddress,
            dropCity,
            dropPincode,
            false,
            _openDropSearchDialog,
            onEdit: _editDrop,
          ),
        ],
      ),
    );
  }

  */

  Widget _contactFields({
    required TextEditingController nameController,
    required TextEditingController mobileController,
    required String nameHint,
    required String mobileHint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(left: 27, top: 10),
      child: Row(
        children: [
          Expanded(
            child: _textField(controller: nameController, hintText: nameHint),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _textField(
              controller: mobileController,
              hintText: mobileHint,
              keyboardType: TextInputType.phone,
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Column(
              children: [
                IconButton(
                  onPressed: () => _pickLocationFromMap(pickup: pickup),
                  icon: Icon(
                    Icons.map_outlined,
                    color: pickup ? const Color(0xFFFFB800) : Colors.black,
                    size: 22,
                  ),
                  tooltip: pickup
                      ? 'Choose pickup on map'
                      : 'Choose drop on map',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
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
          const SizedBox(width: 14),
          Expanded(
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
          TextButton.icon(
            // onPressed: onEdit ?? onTap,
            onPressed: pickup ? _openPickupDetailsSheet : _openDropDetailsSheet,
            icon: Icon(
              Icons.edit,
              color: pickup ? Colors.black : const Color(0xFF17249B),
              size: 18,
            ),
            label: Text(
              'Edit',
              style: TextStyle(
                color: pickup ? Colors.black : const Color(0xFF17249B),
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
          Row(
            children: [
              Expanded(
                child: _dimensionField(
                  controller: box.lengthController,
                  hintText: 'Length (cm)',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dimensionField(
                  controller: box.breadthController,
                  hintText: 'Breadth (cm)',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _dimensionField(
                  controller: box.heightController,
                  hintText: 'Height (cm)',
                ),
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
      onChanged: (_) => setState(() {}),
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

  Future<bool> _validateBeforeReview() async {
    if (addressController.text.trim().isEmpty) {
      _showMessage('Please save the delivery address first');
      return false;
    }
    // if (pickupHouseNumberController.text.trim().isEmpty) {
    //   _showMessage('Please enter pickup housing no. first');
    //   await Future<void>.delayed(const Duration(milliseconds: 350));
    //   if (!mounted) return false;
    //   await _openAddressDetails();
    //   return false;
    // }
    // if (deliveryHouseNumberController.text.trim().isEmpty) {
    //   _showMessage('Please enter drop housing no. first');
    //   await Future<void>.delayed(const Duration(milliseconds: 350));
    //   if (!mounted) return false;
    //   await _openAddressDetails();
    //   return false;
    // }
    if (countryController.text.trim().isEmpty ||
        cityController.text.trim().isEmpty ||
        pinController.text.trim().isEmpty) {
      _showMessage('Please complete and save the delivery address first');
      return false;
    }
    final weight = double.tryParse(approximateWeightController.text.trim());
    if (weight == null || weight <= 0) {
      _showMessage('Please save a valid package weight first');
      return false;
    }
    final pieces = int.tryParse(piecesController.text.trim());
    if (pieces == null || pieces <= 0) {
      _showMessage('Please save a valid package piece count first');
      return false;
    }
    if (selectedPackageType == 'Non-document' &&
        packageBoxes.length != pieces) {
      _showMessage('Please save all package box details first');
      return false;
    }
    if (selectedPackageType == 'Non-document') {
      for (var index = 0; index < packageBoxes.length; index++) {
        final box = packageBoxes[index];
        final length = double.tryParse(box.lengthController.text.trim()) ?? 0;
        final breadth =
            double.tryParse(box.breadthController.text.trim()) ?? 0;
        final height = double.tryParse(box.heightController.text.trim()) ?? 0;
        if (length <= 0 || breadth <= 0 || height <= 0) {
          _showMessage(
            'Please enter Length, Breadth and Height for Box ${index + 1}',
          );
          return false;
        }
      }
    }
    return true;
  }

  Future<void> _reviewAndConfirm({BuildContext? reviewContext}) async {
    if (!await _validateBeforeReview()) return;
    FocusScope.of(context).unfocus();
    final approximateWeight =
        double.tryParse(approximateWeightController.text) ?? 0;
    final volumetricWeight = packageBoxes.fold<double>(
      0,
      (total, box) => total + box.volumetricWeight,
    );
    final weight = approximateWeight > 0 ? approximateWeight : 1.0;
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
      'service_id': 7,
      'sub_service_id': 9,
      'type': 'export',
      'package_type_id': 1,
      'weight': weight,
      'pickup_pincode': pickupPincode.trim(),
      'delivery_pincode': pinController.text.trim(),
      'pickup_lat': pickupLatitude ?? 0,
      'pickup_lng': pickupLongitude ?? 0,
      'drop_lat': dropLatitude ?? 0,
      'drop_lng': dropLongitude ?? 0,
      'country': pickupAddress.isNotEmpty ? 'India' : '',
      'destination': countryController.text.trim(),
      // The rates endpoint accepts prepaid for rate calculation. The actual
      // payment mode remains in payment_mode for post-paid order creation.
      'payment_type': 'prepaid',
      'payment_mode': paymentModeLabel,
      'rate_type': 'forward',
    };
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
    final orderPayload = <String, dynamic>{
      'order_type': 'domestic',
      'service_id': 7,
      'sub_service_id': 9,
      'pickup_date': DateTime.now().toIso8601String().split('T').first,
      'payment_method': 'ONLINE',
      'payment_mode': paymentModeLabel,
      'price': 0,
      'package_type_id': 1,
      'pieces': int.tryParse(piecesController.text) ?? 1,
      'dead_weight': weight,
      'volumetric_weight': volumetricWeight,
      'chargeable_weight': weight > volumetricWeight
          ? weight
          : volumetricWeight,
      'hsn_code': '',
      'boxes': boxes,
      'pickup': {
        'name': pickupNameController.text.trim(),
        'mobile': pickupMobileController.text.trim(),
        'address': pickupAddress,
        'house_no': pickupHouseNumber,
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
        'house_no': dropHouseNumber,
        'city': dropCity,
        'state': dropState,
        'pincode': pinController.text.trim(),
        'lat': dropLatitude ?? 0,
        'lng': dropLongitude ?? 0,
        'country': countryController.text.trim(),
      },
    };
    final provider = context.read<InternationalDetailsProvider>();
    NationalRateResponse? rates = await provider.loadRates(
      payload: ratesPayload,
    );
    if (!mounted) return;
    if (rates == null || rates.rates.isEmpty) {
      _showMessage(provider.errorMessage ?? 'No courier rates available');
      return;
    }
    final rateSummary =
        rates?.rates
            .map(
              (rate) =>
                  '${rate.carrierName}: Rs ${rate.price.toStringAsFixed(2)}'
                  '${rate.deliveryTime.isEmpty ? '' : ' (${rate.deliveryTime})'}',
            )
            .join('\n') ??
        '';
    final confirmationText =
        'From\n'
        'Country: ${ratesPayload['country']}\n'
        'Pickup PIN: ${pickupPincode.trim()}\n\n'
        'To\n'
        'Country: ${countryController.text.trim()}\n'
        'Drop PIN: ${pinController.text.trim()}\n\n'
        'Package\n'
        'Type: $selectedPackageType\n'
        'Weight: $weight kg\n\n'
        'Payment\n'
        'Method: $paymentModeLabel\n\n'
        '${isPrepaid ? 'Available rates\n$rateSummary' : ''}';
    final confirmed = await showDialog<bool>(
      context: reviewContext ?? context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Shipment'),
        content: SingleChildScrollView(child: Text(confirmationText)),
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
        builder: (_) => ChooseCourierInternationalExport(
          approximateWeightKg: approximateWeight,
          volumetricWeightKg: volumetricWeight,
          origin: pickupCity.isEmpty ? 'Pickup' : pickupCity,
          destination: countryController.text.trim().isEmpty
              ? 'Destination'
              : countryController.text.trim(),
          rates: rates,
          orderPayload: orderPayload,
        ),
      ),
    );
  }
  static const Color blue = AppColors.primaryMain;
  static const Color yellow = AppColors.primaryButton;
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
        backgroundColor: const Color(0xFFF4F4FA),
        // appBar: AppBar(
        //   backgroundColor: const Color(0xFFF4F4FA),
        //   elevation: 0,
        //   foregroundColor: Colors.black,
        //   title: const Text(
        //     'International Export Details',
        //     style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        //   ),
        // ),
        body: Column(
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
                _buildRouteMap(),
              ],
      
              // SizedBox(
              //   width: double.infinity,
              //   child: OutlinedButton.icon(
              //     onPressed: _openAddressDetails,
              //     icon: const Icon(Icons.location_on_outlined),
              //     label: const Text('Delivery Address'),
              //     style: OutlinedButton.styleFrom(
              //       foregroundColor: const Color(0xFF17249B),
              //       padding: const EdgeInsets.symmetric(vertical: 14),
              //       side: const BorderSide(color: Color(0xFF17249B)),
              //       shape: RoundedRectangleBorder(
              //         borderRadius: BorderRadius.circular(14),
              //       ),
              //     ),
              //   ),
              // ),
              // SizedBox(height: 10),
              // ignore: dead_code
              if (false) ...[
                _label('DELIVERY ADDRESS'),
                _textField(
                  controller: addressController,
                  hintText: 'Full address',
                ),
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _textField(
                        controller: pickupHouseNumberController,
                        hintText: 'Pickup housing no.',
                        key: const ValueKey('pickup_housing_no'),
                        onChanged: (value) {
                          pickupHouseNumber = value;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _textField(
                        controller: deliveryHouseNumberController,
                        hintText: 'Drop housing no.',
                        key: const ValueKey('drop_housing_no'),
                        onChanged: (value) {
                          dropHouseNumber = value;
                        },
                      ),
                    ),
                  ],
                ),
      
                _label('APPROX. WEIGHT (KG)'),
                _textField(
                  controller: approximateWeightController,
                  hintText: 'e.g. 2.5',
                  keyboardType: TextInputType.number,
                ),
      
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('DROP COUNTRY'),
                          _textField(
                            controller: countryController,
                            hintText: 'Country',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('DROP CITY'),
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
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                            readOnly: true,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label('DROP PIN'),
                          _textField(
                            controller: pinController,
                            hintText: 'Drop PIN',
                            keyboardType: TextInputType.number,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
      
              // SizedBox(
              //   width: double.infinity,
              //   child: OutlinedButton.icon(
              //     onPressed: _openPackageDetails,
              //     icon: const Icon(Icons.inventory_2_outlined),
              //     label: const Text('Select Your Package'),
              //     style: OutlinedButton.styleFrom(
              //       foregroundColor: const Color(0xFF17249B),
              //       padding: const EdgeInsets.symmetric(vertical: 14),
              //       side: const BorderSide(color: Color(0xFF17249B)),
              //       shape: RoundedRectangleBorder(
              //         borderRadius: BorderRadius.circular(14),
              //       ),
              //     ),
              //   ),
              // ),
      
              // ignore: dead_code
              if (false) ...[
                InkWell(
                  onTap: _openPackageDetails,
                  borderRadius: BorderRadius.circular(8),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      'Select Your Package',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF17249B),
                      ),
                    ),
                  ),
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
              ],
            ],
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            height: 57,
            child: ElevatedButton(
              onPressed: () => _openPackageDetails(reviewOnSave: true),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFFC400),
                foregroundColor: const Color(0xFF101B8F),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Next →',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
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
        padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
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
                  'International Export Details',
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
  /// Loads the real road route between pickup and drop.
  /// Overseas routes have no road, so those keep the curved line.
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
      // Keep the curved fallback line if directions are unavailable.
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
    final controller = _routeMapController;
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
                60,
              ),
      );
    } catch (_) {
      // The map may have been removed while the camera was moving.
    }
  }

  Widget _buildRouteMap() {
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
      height: 350,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Stack(
          children: [
            gmaps.GoogleMap(
              onMapCreated: (controller) {
                _routeMapController = controller;
                unawaited(_fitRouteOnMap(pickup, drop));
              },
              initialCameraPosition: const gmaps.CameraPosition(
                target: gmaps.LatLng(22.5726, 88.3639),
                zoom: 3,
              ),
              gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                Factory<OneSequenceGestureRecognizer>(
                  () => EagerGestureRecognizer(),
                ),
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
                  points: _routePoints.isEmpty
                      ? _curvedRoutePoints(pickup, drop)
                      : _routePoints,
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
                      onPressed: () => _routeMapController?.animateCamera(
                        gmaps.CameraUpdate.zoomIn(),
                      ),
                    ),
                    const Divider(height: 1),
                    IconButton(
                      tooltip: 'Zoom out',
                      icon: const Icon(Icons.remove),
                      onPressed: () => _routeMapController?.animateCamera(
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

  List<gmaps.LatLng> _curvedRoutePoints(
    gmaps.LatLng pickup,
    gmaps.LatLng drop,
  ) {
    final deltaLatitude = drop.latitude - pickup.latitude;
    final deltaLongitude = drop.longitude - pickup.longitude;
    final distance = math.sqrt(
      deltaLatitude * deltaLatitude + deltaLongitude * deltaLongitude,
    );
    if (distance == 0) return [pickup, drop];

    final curveOffset = (distance * 0.35).clamp(0.01, 8.0);
    final control = gmaps.LatLng(
      (pickup.latitude + drop.latitude) / 2 -
          deltaLongitude / distance * curveOffset,
      (pickup.longitude + drop.longitude) / 2 +
          deltaLatitude / distance * curveOffset,
    );

    return List<gmaps.LatLng>.generate(20, (index) {
      final t = index / 19;
      final inverse = 1 - t;
      return gmaps.LatLng(
        inverse * inverse * pickup.latitude +
            2 * inverse * t * control.latitude +
            t * t * drop.latitude,
        inverse * inverse * pickup.longitude +
            2 * inverse * t * control.longitude +
            t * t * drop.longitude,
      );
    });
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
      return '${location.name} ${location.mobile} ${location.country} ${location.address} ${location.city} ${location.pincode}'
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
                                        if (location.country.trim().isNotEmpty)
                                          Padding(
                                            padding: const EdgeInsets.only(
                                              top: 3,
                                            ),
                                            child: Text(
                                              location.country,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Color(0xFF172786),
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                              ),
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
