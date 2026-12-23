import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:dio/dio.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/dashboard/dashboard_scren.dart';
import 'package:yogayog/loginscreen/provider/login_save_provider.dart';
import 'package:provider/provider.dart';

class LoginSaveScreen extends StatefulWidget {
  final String mobileNumber;

  const LoginSaveScreen({super.key, required this.mobileNumber});

  @override
  State<LoginSaveScreen> createState() => _LoginSaveScreenState();
}

class _LoginSaveScreenState extends State<LoginSaveScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final emailOtpController = TextEditingController();
  final pinController = TextEditingController();
  final cityController = TextEditingController();
  final stateController = TextEditingController();
  final addressController = TextEditingController();

  String? accountType;
  String? paymentMode;
  bool acceptedTerms = false;
  int _pincodeLookupRequest = 0;

  static const Color cyan = Color(0xFF19C7D4);
  // static const Color primaryBlue = Color(0xFF29358F);
  // static const Color yellow = Color(0xFFFFC400);

  static const Color primaryBlue = AppColors.primaryMain;
  static const Color yellow = AppColors.primaryButton;
  static const _googlePlacesApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyC6atqg-XZ8SVzSlLrt5W5mhCgkG-8h6Lo',
  );

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    emailOtpController.dispose();
    pinController.dispose();
    cityController.dispose();
    stateController.dispose();
    addressController.dispose();
    super.dispose();
  }

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) return;

    if (!acceptedTerms) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please accept the terms and conditions')),
      );
      return;
    }

    final provider = context.read<LoginSaveProvider>();
    if (!provider.emailOtpVerified) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please verify your email OTP first')),
      );
      return;
    }

    final created = await provider.registerCustomer(
      name: nameController.text.trim(),
      email: emailController.text.trim(),
      clientType: accountType!.toLowerCase(),
      paymentMode: paymentMode!.toLowerCase(),
      address: addressController.text.trim(),
      city: cityController.text.trim(),
      state: stateController.text.trim(),
      pincode: pinController.text.trim(),
      mobile: widget.mobileNumber,
    );
    if (!mounted) return;

    if (!created) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Unable to create account'),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          provider.response?.message ?? 'Account created successfully',
        ),
      ),
    );
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const Dashboard()),
    );
  }

  Future<void> _sendEmailOtp() async {
    final email = emailController.text.trim();
    final name = nameController.text.trim();
    if (name.isEmpty || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter name and email first')),
      );
      return;
    }

    final provider = context.read<LoginSaveProvider>();
    final sent = await provider.sendEmailOtp(email: email, name: name);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          sent
              ? 'Verification code sent to your email'
              : provider.errorMessage ?? 'Unable to send email OTP',
        ),
      ),
    );

    if (sent) {
      await _showEmailOtpDialog();
    }
  }

  Future<void> _showEmailOtpDialog() async {
    emailOtpController.clear();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Enter OTP'),
          content: TextField(
            controller: emailOtpController,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              hintText: 'Enter the OTP sent to your email',
              counterText: '',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: context.watch<LoginSaveProvider>().isVerifyingEmailOtp
                  ? null
                  : () async {
                      if (emailOtpController.text.trim().length < 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid OTP')),
                        );
                        return;
                      }
                      final provider = context.read<LoginSaveProvider>();
                      final verified = await provider.verifyEmailOtp(
                        email: emailController.text.trim(),
                        otp: emailOtpController.text.trim(),
                      );
                      if (!mounted) return;
                      if (verified) {
                        Navigator.pop(dialogContext);
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              provider.errorMessage ?? 'Invalid OTP',
                            ),
                          ),
                        );
                      }
                    },
              child: context.watch<LoginSaveProvider>().isVerifyingEmailOtp
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Verify'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _loadAddressFromPincode(String value) async {
    final pincode = value.trim();
    if (pincode.length != 6 || _googlePlacesApiKey.isEmpty) return;

    final requestId = ++_pincodeLookupRequest;
    try {
      final geocodeResponse = await Dio().get(
        'https://maps.googleapis.com/maps/api/geocode/json',
        queryParameters: {
          'address': '$pincode, India',
          'components': 'country:IN|postal_code:$pincode',
          'key': _googlePlacesApiKey,
        },
      );
      final geocodeData = geocodeResponse.data;
      final results = geocodeData is Map ? geocodeData['results'] : null;
      if (geocodeData is! Map ||
          geocodeData['status'] != 'OK' ||
          results is! List ||
          results.isEmpty) {
        return;
      }

      final firstResult = results.first;
      if (firstResult is! Map) return;
      final placeId = firstResult['place_id']?.toString() ?? '';
      if (placeId.isEmpty) return;

      final response = await Dio().get(
        'https://maps.googleapis.com/maps/api/place/details/json',
        queryParameters: {
          'place_id': placeId,
          'fields': 'formatted_address,address_component,geometry',
          'key': _googlePlacesApiKey,
        },
      );

      if (!mounted || requestId != _pincodeLookupRequest) return;
      final data = response.data;
      final result = data is Map ? data['result'] : null;
      if (data is! Map || data['status'] != 'OK' || result is! Map) return;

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

      final city = component('locality').isNotEmpty
          ? component('locality')
          : component('administrative_area_level_2');
      final state = component('administrative_area_level_1');
      final address = result['formatted_address']?.toString() ?? '';

      if (address.isNotEmpty) addressController.text = address;
      if (city.isNotEmpty) cityController.text = city;
      if (state.isNotEmpty) stateController.text = state;
    } catch (_) {
      // Keep the existing user-entered values when the lookup fails.
    }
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
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Container(
            color: Colors.white,
            child: Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(14),
                child: Column(
                children: [
                  _buildHeader(),
      
                  const SizedBox(height: 22),
      
                  _inputField(
                    controller: nameController,
                    hint: 'Enter Full Name',
                    icon: Icons.account_circle_outlined,
                  ),
      
                  const SizedBox(height: 14),
      
                  _selectField(
                    value: accountType,
                    hint: 'Select Account type',
                    icon: Icons.manage_accounts_outlined,
                    items: const ['Individual', 'Business', 'Corporate'],
                    onChanged: (value) {
                      setState(() => accountType = value);
                    },
                  ),
      
                  const SizedBox(height: 14),
      
                  _selectField(
                    value: paymentMode,
                    hint: 'Select Payment mode',
                    icon: Icons.qr_code_2,
                    items: const ['Prepaid', 'Postpaid'],
                    onChanged: (value) {
                      setState(() => paymentMode = value);
                    },
                  ),
      
                  const SizedBox(height: 14),
      
                  _inputField(
                    controller: emailController,
                    hint: 'Enter Email',
                    icon: Icons.mark_email_unread_outlined,
                    keyboardType: TextInputType.emailAddress,
                  ),
      
                  const SizedBox(height: 16),
      
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      width: 150,
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              context.watch<LoginSaveProvider>().emailOtpVerified
                              ? Colors.green
                              : yellow,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed:
                            context.watch<LoginSaveProvider>().isSendingEmailOtp
                            ? null
                            : _sendEmailOtp,
                        child:
                            context.watch<LoginSaveProvider>().isSendingEmailOtp
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(
                                context
                                        .watch<LoginSaveProvider>()
                                        .emailOtpVerified
                                    ? 'Verified'
                                    : context
                                          .watch<LoginSaveProvider>()
                                          .emailOtpSent
                                    ? 'Sent OTP'
                                    : 'Verify Mail',
                                style: const TextStyle(fontSize: 16),
                              ),
                      ),
                    ),
                  ),
      
                  const SizedBox(height: 8),
      
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          color: Colors.red,
                          size: 25,
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Address Details',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
      
                  const SizedBox(height: 14),
      
                  _inputField(
                    controller: pinController,
                    hint: 'Enter pin code',
                    icon: Icons.location_on_outlined,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    onChanged: _loadAddressFromPincode,
                  ),
      
                  const SizedBox(height: 14),
      
                  Row(
                    children: [
                      Expanded(
                        child: _inputField(
                          controller: cityController,
                          hint: 'Enter City',
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _inputField(
                          controller: stateController,
                          hint: 'Enter State',
                        ),
                      ),
                    ],
                  ),
      
                  const SizedBox(height: 14),
      
                  _inputField(
                    controller: addressController,
                    hint: 'Enter Address',
                    icon: Icons.location_on_outlined,
                    maxLines: 1,
                  ),
      
                  const SizedBox(height: 10),
      
                  Row(
                    children: [
                      Checkbox(
                        value: acceptedTerms,
                        activeColor: cyan,
                        onChanged: (value) {
                          setState(() {
                            acceptedTerms = value ?? false;
                          });
                        },
                      ),
                      const Expanded(
                        child: Text(
                          'I accept the terms and conditions',
                          style: TextStyle(fontSize: 14),
                        ),
                      ),
                    ],
                  ),
      
                  const SizedBox(height: 8),
      
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          context.watch<LoginSaveProvider>().isLoading ||
                              !context.watch<LoginSaveProvider>().emailOtpVerified
                          ? null
                          : _createAccount,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: yellow,
                        foregroundColor: primaryBlue,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
      
                      child: context.watch<LoginSaveProvider>().isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text(
                              'Create Account',
                              style: TextStyle(fontSize: 14, color: Colors.white),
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

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
      decoration: const BoxDecoration(
        color: primaryBlue,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(30),
          topRight: Radius.circular(30),
          bottomLeft: Radius.circular(8),
          bottomRight: Radius.circular(8),
        ),
      ),
      child: Column(
        children: [
          Image.asset(
            'assets/images/logo.png',
            height: 40,
            errorBuilder: (_, __, ___) {
              return const Text(
                'YOGAYOG',
                style: TextStyle(
                  color: Colors.black,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              );
            },
          ),

          const SizedBox(height: 4),

          const Text(
            'Create Your Profile',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),

          const SizedBox(height: 3),

          const Text(
            'Join us to securely manage your shipments',
            style: TextStyle(
              color: Colors.white,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _inputField({
    required TextEditingController controller,
    required String hint,
    IconData? icon,
    TextInputType? keyboardType,
    int maxLines = 1,
    int? maxLength,
    ValueChanged<String>? onChanged,
  }) {
    return TextFormField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      inputFormatters: maxLength != null
          ? [FilteringTextInputFormatter.digitsOnly]
          : null,
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Required';
        }
        return null;
      },
      decoration: InputDecoration(
        counterText: '',
        hintText: hint,
        prefixIcon: icon == null ? null : Icon(icon, color: Colors.black),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Colors.black),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: cyan, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
    );
  }

  Widget _selectField({
    required String? value,
    required String hint,
    required IconData icon,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Required';
        }
        return null;
      },
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: Colors.black),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: Colors.black),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(9),
          borderSide: const BorderSide(color: cyan, width: 2),
        ),
      ),
      items: items.map((item) {
        return DropdownMenuItem(value: item, child: Text(item));
      }).toList(),
      onChanged: onChanged,
    );
  }
}
