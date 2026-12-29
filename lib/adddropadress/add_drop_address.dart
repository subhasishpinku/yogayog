import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yogayog/adddropadress/add_drop_address_service.dart';
import 'package:yogayog/adddropadress/provider/add_drop_address_provider.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/home_service.dart';

class AddDropAddress extends StatefulWidget {
  const AddDropAddress({super.key, this.serviceId = 1});
  final int serviceId;

  @override
  State<AddDropAddress> createState() => _AddDropAddressState();
}

class _AddDropAddressState extends State<AddDropAddress> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _mobile = TextEditingController();
  final _house = TextEditingController();
  final _street = TextEditingController();
  final _city = TextEditingController();
  final _district = TextEditingController();
  final _state = TextEditingController();
  final _pin = TextEditingController();
  final _country = TextEditingController(text: 'India');
  final _countryCode = TextEditingController(text: 'IN');
  final _lat = TextEditingController();
  final _lon = TextEditingController();

  final _addressService = AddDropAddressService();
  PincodeAddress? _pincodeAddress;
  bool _isLoadingPincode = false;
  bool _showAreas = false;
  String? _pincodeMessage;
  String _selectedArea = '';
  final _suggestionsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _loadSavedName();
  }

  Future<void> _loadSavedName() async {
    final preferences = await SharedPreferences.getInstance();
    final name = preferences.getString(HomeService.profileNameKey) ?? '';
    // Do not overwrite a name the user has already started typing.
    if (!mounted || _name.text.isNotEmpty) return;
    _name.text = name.trim();
  }

  Future<void> _onPincodeChanged(String value) async {
    final pincode = value.trim();
    setState(() {
      _pincodeAddress = null;
      _showAreas = false;
      _pincodeMessage = null;
      _isLoadingPincode = pincode.length == 6;
      _lat.clear();
      _lon.clear();
    });
    if (pincode.length != 6) return;

    PincodeAddress? address;
    String? message;
    try {
      address = await _addressService.getPincodeAddress(pincode);
      if (address == null) message = 'No address found for this PIN code';
    } catch (_) {
      message = 'Unable to load address. Please enter it manually.';
    }
    // Ignore the result if the PIN code was changed in the meantime.
    if (!mounted || _pin.text.trim() != pincode) return;
    setState(() {
      _isLoadingPincode = false;
      _pincodeMessage = message;
      _pincodeAddress = address;
      _showAreas = address != null;
    });
    // Scroll the suggestions out from behind the keyboard.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final suggestionsContext = _suggestionsKey.currentContext;
      if (suggestionsContext == null) return;
      Scrollable.ensureVisible(
        suggestionsContext,
        duration: const Duration(milliseconds: 250),
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    });
  }

  /// Fills the form from the tapped suggestion. [area] is empty when the PIN
  /// code has no separate areas; the street is then left as it is.
  void _selectSuggestion(PincodeAddress address, String area) {
    FocusScope.of(context).unfocus();
    var street = _street.text.trim();
    // Replace the previously suggested area, keep what the user typed.
    if (_selectedArea.isNotEmpty && street.endsWith(_selectedArea)) {
      street = street
          .substring(0, street.length - _selectedArea.length)
          .replaceFirst(RegExp(r',\s*$'), '');
    }
    setState(() {
      _street.text = [
        street,
        area,
      ].where((value) => value.isNotEmpty).join(', ');
      if (address.city.isNotEmpty) _city.text = address.city;
      if (address.district.isNotEmpty) _district.text = address.district;
      if (address.state.isNotEmpty) _state.text = address.state;
      _lat.text = address.latitude?.toString() ?? '';
      _lon.text = address.longitude?.toString() ?? '';
      _selectedArea = area;
      _showAreas = false;
    });
  }

  String get _addressType {
    switch (widget.serviceId) {
      case 4:
        return 'National';
      case 7:
        return 'International';
      default:
        return 'Local';
    }
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _mobile,
      _house,
      _street,
      _city,
      _district,
      _state,
      _pin,
      _country,
      _countryCode,
      _lat,
      _lon,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AddDropAddressProvider>();
    const black = AppColors.primaryMain;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ), 
      child: Scaffold(
        backgroundColor: black,
        body: SafeArea(
          child: Container(
            color: const Color(0xFFF4F4FA),
            child: Column(
              children: [
                _header(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _field('FULL NAME', 'Enter full name', _name),
                          _field(
                            'MOBILE NUMBER',
                            '9876543210',
                            _mobile,
                            type: TextInputType.phone,
                          ),
                          _field('HOUSE NUMBER', '12A', _house),
                          _field('STREET', 'Main Road', _street),
                          Row(
                            children: [
                              Expanded(child: _field('CITY', 'Delhi', _city)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _field(
                                  'PIN CODE',
                                  '110001',
                                  _pin,
                                  type: TextInputType.number,
                                  onChanged: _onPincodeChanged,
                                ),
                              ),
                            ],
                          ),
                          _pincodeSuggestions(),
                          _field('DISTRICT', 'Central Delhi', _district),
                          _field('STATE', 'Delhi', _state),
                          const SizedBox(height: 10),
                          SizedBox(
                            width: double.infinity,
                            height: 57,
                            child: ElevatedButton(
                              onPressed: provider.isLoading ? null : _saveAddress,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryButton,
                                foregroundColor: AppColors.primaryBlue,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(15),
                                ),
                              ),
                              child: provider.isLoading
                                  ? const CircularProgressIndicator()
                                  : const Text(
                                      'Save Address',
                                      style: TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                            ),
                          ),
                          if (provider.errorMessage != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              provider.errorMessage!,
                              style: const TextStyle(color: Colors.red),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() => Container(
    width: double.infinity,
    color: AppColors.primaryMain,
    padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.arrow_back, color: Colors.white),
              // style: IconButton.styleFrom(backgroundColor: const Color(0xFF4D59A7)),
            ),
            const SizedBox(width: 7),
            Text(
              'Add Drop Address',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          'Save your $_addressType address for faster bookings',
          style: TextStyle(color: Color(0xFFD2D5FF), fontSize: 13),
        ),
      ],
    ),
  );

  Widget _pincodeSuggestions() {
    if (_isLoadingPincode) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 14),
        child: LinearProgressIndicator(),
      );
    }
    if (_pincodeMessage != null) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Text(
          _pincodeMessage!,
          style: const TextStyle(color: Colors.red, fontSize: 12),
        ),
      );
    }
    final address = _pincodeAddress;
    if (address == null || !_showAreas) return const SizedBox.shrink();
    final areas = address.areas.isEmpty ? const [''] : address.areas;
    return Container(
      key: _suggestionsKey,
      margin: const EdgeInsets.only(bottom: 14),
      constraints: const BoxConstraints(maxHeight: 220),
      child: Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFFD8D8E0)),
        ),
        child: ListView.builder(
          shrinkWrap: true,
          padding: EdgeInsets.zero,
          itemCount: areas.length,
          itemBuilder: (context, index) {
            final area = areas[index];
            return ListTile(
              dense: true,
              leading: const Icon(Icons.location_on_outlined),
              title: Text(area.isEmpty ? address.city : area),
              subtitle: Text(
                '${address.city}, ${address.district}, '
                '${address.state} - ${address.pincode}',
              ),
              onTap: () => _selectSuggestion(address, area),
            );
          },
        ),
      ),
    );
  }

  Widget _field(
    String label,
    String hint,
    TextEditingController controller, {
    TextInputType? type,
    ValueChanged<String>? onChanged,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      keyboardType: type,
      onChanged: onChanged,
      validator: (value) =>
          value == null || value.trim().isEmpty ? 'Required' : null,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
  );

  Future<void> _saveAddress() async {
    if (!_formKey.currentState!.validate()) return;
    final payload = {
      'name': _name.text.trim(),
      'mobile': _mobile.text.trim(),
      'service_id': widget.serviceId,
      'house_numb': _house.text.trim(),
      'street': _street.text.trim(),
      'city': _city.text.trim(),
      'district': _district.text.trim(),
      'state': _state.text.trim(),
      'pin': _pin.text.trim(),
      'country': _country.text.trim(),
      'country_cde': _countryCode.text.trim(),
      'lat': double.tryParse(_lat.text.trim()),
      'lon': double.tryParse(_lon.text.trim()),
    };
    final success = await context
        .read<AddDropAddressProvider>()
        .addPickupAddress(payload: payload);
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pickup address saved successfully')),
      );
      Navigator.pop(context, true);
    }
  }
}
