import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/home_service.dart';
import 'package:yogayog/dashboard/dashboard_scren.dart';
import 'package:yogayog/homescreen/home_provider.dart';
import 'package:yogayog/loginscreen/provider/auth_provider.dart';
import 'package:yogayog/loginscreen/provider/login_save_provider.dart';
import 'package:yogayog/otpscreen/provider/otp_provider.dart';
import 'package:yogayog/profile/provider/profile_provider.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  static const _emailVerifiedKey = 'profile_email_verified';
  static const _verifiedEmailKey = 'profile_verified_email';
  static const _mobileVerifiedKey = 'profile_mobile_verified';
  static const _verifiedMobileKey = 'profile_verified_mobile';
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _accountTypeController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _pinController = TextEditingController();
  final _stateController = TextEditingController();
  final _emailOtpController = TextEditingController();
  final _mobileOtpController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  XFile? _profileImage;
  bool _filled = false;
  bool _emailVerified = false;
  bool _mobileVerified = false;
  int _currentStep = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeProvider>().loadProfile();
      _loadStoredVerification();
    });
  }

  Future<void> _loadStoredVerification() async {
    final preferences = await SharedPreferences.getInstance();
    final verifiedEmail = preferences.getString(_verifiedEmailKey) ?? '';
    final savedEmail = preferences.getString(HomeService.profileEmailKey) ?? '';
    final verifiedMobile = preferences.getString(_verifiedMobileKey) ?? '';
    final savedMobile = preferences.getString(HomeService.profileMobileKey) ?? '';
    if (!mounted) return;
    setState(() {
      _emailVerified =
          preferences.getBool(_emailVerifiedKey) == true &&
          verifiedEmail.isNotEmpty &&
          verifiedEmail == savedEmail;
      _mobileVerified =
          preferences.getBool(_mobileVerifiedKey) == true &&
          verifiedMobile.isNotEmpty &&
          verifiedMobile == savedMobile;
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _nameController,
      _emailController,
      _mobileController,
      _accountTypeController,
      _addressController,
      _cityController,
      _pinController,
      _stateController,
      _emailOtpController,
      _mobileOtpController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _fillProfile(ProfileData profile) {
    if (_filled) return;
    _nameController.text = profile.name;
    _emailController.text = profile.email;
    _mobileController.text = profile.mobile;
    _accountTypeController.text = profile.accountType ?? '';
    _addressController.text = profile.address ?? '';
    _cityController.text = profile.city ?? '';
    _pinController.text = profile.pin ?? '';
    _stateController.text = profile.state ?? '';
    _filled = true;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<HomeProvider>();
    final profile = provider.profile;
    if (profile != null) _fillProfile(profile);
    const black = AppColors.primaryMain;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F4FA),
        appBar: AppBar(
          backgroundColor: AppColors.primaryMain,
          foregroundColor: Colors.white,
          elevation: 0,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: AppColors.primaryMain,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Color(0xFFF4F4FA),
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          title: const Text('Edit Profile'),
        ),
        body: SafeArea(
          child: provider.isLoading && profile == null
              ? const Center(child: CircularProgressIndicator())
              : Form(
                  key: _formKey,
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(14, 16, 14, 24),
                    child: Column(
                      children: [
                        _profileBanner(profile),
                        const SizedBox(height: 5),
                        _stepIndicator(),
                        const SizedBox(height: 12),
                        ..._stepContent(profile),
                        const SizedBox(height: 16),
                        _stepButton(),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _stepIndicator() {
    return Row(
      children: List.generate(3, (index) {
        final active = index <= _currentStep;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: index == 2 ? 0 : 6),
            height: 5,
            decoration: BoxDecoration(
              color: active ? AppColors.primaryMain : const Color(0xFFE0E2E8),
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        );
      }),
    );
  }

  List<Widget> _stepContent(ProfileData? profile) {
    if (_currentStep == 0) {
      return [
        _sectionCard(
          title: 'Personal Information',
          icon: Icons.person_outline,
          children: [
            _field('FULL NAME', _nameController, 'Enter full name'),
            _fieldWithVerify(
              'EMAIL',
              _emailController,
              'Email address',
              onVerify: _verifyProfileEmail,
              keyboardType: TextInputType.emailAddress,
              verified: _emailVerified,
            ),
            _fieldWithVerify(
              'MOBILE NUMBER',
              _mobileController,
              'Mobile number',
              keyboardType: TextInputType.phone,
              onVerify: _verifyProfileMobile,
              verified: _mobileVerified,
            ),
          ],
        ),
      ];
    }

    if (_currentStep == 1) {
      return [
        _sectionCard(
          title: 'Address Information',
          icon: Icons.location_on_outlined,
          children: [
            _field('ADDRESS', _addressController, 'Full address'),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _field('CITY', _cityController, 'City')),
                const SizedBox(width: 10),
                Expanded(
                  child: _field(
                    'PIN CODE',
                    _pinController,
                    'PIN code',
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            _field('STATE', _stateController, 'State'),
          ],
        ),
      ];
    }

    return [_kycInformationCard(profile)];
  }

  Widget _stepButton() {
    final isLastStep = _currentStep == 2;
    return Row(
      children: [
        if (_currentStep > 0) ...[
          Expanded(
            child: SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _currentStep--),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Previous'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.primaryMain,
                  side: const BorderSide(color: AppColors.primaryMain),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                if (isLastStep) {
                  _saveProfile();
                } else if (_currentStep == 0 &&
                    (!_emailVerified || !_mobileVerified)) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Please verify both email and mobile number first',
                      ),
                    ),
                  );
                } else {
                  setState(() => _currentStep++);
                }
              },
              icon: Icon(isLastStep ? Icons.save_outlined : Icons.arrow_forward),
              label: Text(isLastStep ? 'Save Changes' : 'Next'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryButton,
                foregroundColor: AppColors.primaryMain,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _profileBanner(ProfileData? profile) {
    final initials = profile?.initials ?? 'U';
    final profilePic = profile?.profilePic?.trim();
    final ImageProvider<Object>? profileImageProvider = _profileImage != null
        ? FileImage(File(_profileImage!.path))
        : (profilePic != null && profilePic.isNotEmpty
              ? NetworkImage(
                  profilePic.startsWith('http')
                      ? profilePic
                      : 'https://courier.yogayog.net/$profilePic',
                )
              : null);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primaryMain,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: _pickProfileImage,
            borderRadius: BorderRadius.circular(32),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 27,
                  backgroundColor: AppColors.primaryButton,
                  backgroundImage: profileImageProvider,
                  child: profileImageProvider == null
                      ? Text(
                          initials,
                          style: const TextStyle(
                            color: AppColors.primaryMain,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        )
                      : null,
                ),
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(
                      color: AppColors.primaryButton,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.photo_camera_outlined,
                      size: 13,
                      color: AppColors.primaryMain,
                    ),
                  ),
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
                  profile?.name.isNotEmpty == true
                      ? profile!.name
                      : 'Your Profile',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Update your profile information',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primaryMain),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.primaryMain,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 7),
          ...children,
        ],
      ),
    );
  }

  Widget _kycInformationCard(ProfileData? profile) {
    String valueOrNA(String? value) {
      final text = value?.trim() ?? '';
      return text.isEmpty || text.toLowerCase() == 'null' ? 'N/A' : text;
    }

    return _sectionCard(
      title: 'KYC Information',
      icon: Icons.verified_user_outlined,
      children: [
        _kycRow('PAN', valueOrNA(profile?.pan)),
        _kycRow('Voter ID', valueOrNA(profile?.voterNo)),
      ],
    );
  }

  Widget _kycRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              color: value == 'N/A' ? Colors.grey : Colors.black87,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String hint, {
    bool readOnly = false,
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 4),
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF667085),
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: .2,
              ),
            ),
          ),
          TextFormField(
            controller: controller,
            readOnly: readOnly,
            keyboardType: keyboardType,
            validator: (value) => label == 'FULL NAME' && value!.trim().isEmpty
                ? 'Name is required'
                : null,
            decoration: InputDecoration(
              hintText: hint,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              filled: true,
              fillColor: readOnly ? const Color(0xFFF1F2F6) : Colors.white,
              suffixIcon: readOnly
                  ? const Icon(Icons.lock_outline, size: 17)
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE0E2E8)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: Color(0xFFE0E2E8)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(
                  color: AppColors.primaryMain,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fieldWithVerify(
    String label,
    TextEditingController controller,
    String hint, {
    required VoidCallback onVerify,
    TextInputType? keyboardType,
    bool verified = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _field(
            label,
            controller,
            hint,
            readOnly: true,
            keyboardType: keyboardType,
          ),
        ),
        const SizedBox(width: 8),
        Padding(
          padding: const EdgeInsets.only(top: 22),
          child: SizedBox(
            height: 45,
            child: ElevatedButton(
              onPressed: verified ? null : onVerify,
              style: ElevatedButton.styleFrom(
                backgroundColor: verified
                    ? Colors.green
                    : AppColors.primaryButton,
                foregroundColor: verified
                    ? Colors.white
                    : AppColors.primaryMain,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: Text(
                verified ? 'VERIFIED' : 'VERIFY',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _verifyProfileEmail() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid email address first')),
      );
      return;
    }

    final provider = context.read<LoginSaveProvider>();
    final sent = await provider.sendEmailOtp(
      email: email,
      name: _nameController.text.trim(),
    );
    if (!mounted) return;

    if (!sent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Unable to send email OTP'),
        ),
      );
      return;
    }

    _emailOtpController.clear();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
          contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryMain.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.mark_email_read_outlined,
                  color: AppColors.primaryMain,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Verify Email',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: TextField(
            controller: _emailOtpController,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Email OTP',
              hintText: 'Enter the OTP sent to your email',
              counterText: '',
              prefixIcon: Icon(Icons.lock_outline),
              filled: true,
              fillColor: Color(0xFFF5F6FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed:
                  dialogContext.watch<LoginSaveProvider>().isVerifyingEmailOtp
                  ? null
                  : () async {
                      final otp = _emailOtpController.text.trim();
                      if (otp.length < 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid OTP')),
                        );
                        return;
                      }

                      final verified = await provider.verifyEmailOtp(
                        email: email,
                        otp: otp,
                      );
                      if (!mounted) return;

                      if (verified) {
                        setState(() => _emailVerified = true);
                        final preferences =
                            await SharedPreferences.getInstance();
                        await preferences.setBool(_emailVerifiedKey, true);
                        await preferences.setString(_verifiedEmailKey, email);
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Email verified successfully'),
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              provider.errorMessage ?? 'Invalid email OTP',
                            ),
                          ),
                        );
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryMain,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: dialogContext.watch<LoginSaveProvider>().isVerifyingEmailOtp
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

  Future<void> _verifyProfileMobile() async {
    final mobile = _mobileController.text.trim();
    if (!RegExp(r'^\d{10}$').hasMatch(mobile)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid 10-digit mobile number')),
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    final sent = await authProvider.sendOtp(mobile);
    if (!mounted) return;

    if (!sent) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(authProvider.errorMessage ?? 'Unable to send OTP'),
        ),
      );
      return;
    }

    _mobileOtpController.clear();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          titlePadding: const EdgeInsets.fromLTRB(22, 22, 22, 8),
          contentPadding: const EdgeInsets.fromLTRB(22, 8, 22, 0),
          title: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primaryMain.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.phone_android_outlined,
                  color: AppColors.primaryMain,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Verify Mobile Number',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          content: TextField(
            controller: _mobileOtpController,
            autofocus: true,
            keyboardType: TextInputType.number,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Mobile OTP',
              hintText: 'Enter the OTP sent to your mobile',
              counterText: '',
              prefixIcon: Icon(Icons.lock_outline),
              filled: true,
              fillColor: Color(0xFFF5F6FA),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(12)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: dialogContext.watch<OtpProvider>().isLoading
                  ? null
                  : () async {
                      final otp = _mobileOtpController.text.trim();
                      if (otp.length < 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Enter a valid OTP')),
                        );
                        return;
                      }

                      final verified = await context.read<OtpProvider>().verifyOtp(
                        mobile: mobile,
                        otp: otp,
                      );
                      if (!mounted) return;

                      if (verified) {
                        setState(() => _mobileVerified = true);
                        final preferences =
                            await SharedPreferences.getInstance();
                        await preferences.setBool(_mobileVerifiedKey, true);
                        await preferences.setString(_verifiedMobileKey, mobile);
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Mobile verified successfully'),
                          ),
                        );
                      } else {
                        final otpProvider = context.read<OtpProvider>();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              otpProvider.errorMessage ?? 'Invalid mobile OTP',
                            ),
                          ),
                        );
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryMain,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: dialogContext.watch<OtpProvider>().isLoading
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

  void _showVerifyMessage(String type) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$type verification will be available soon.')),
    );
  }

  Future<void> _pickProfileImage() async {
    final image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image == null || !mounted) return;
    setState(() => _profileImage = image);
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final provider = context.read<ProfileProvider>();
    final updated = await provider.updateProfile(
      name: _nameController.text.trim(),
      address: _addressController.text.trim(),
      pincode: _pinController.text.trim(),
      city: _cityController.text.trim(),
      state: _stateController.text.trim(),
      file: _profileImage,
    );
    if (!mounted) return;

    if (!updated) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Unable to update profile'),
        ),
      );
      return;
    }

    _filled = false;
    await context.read<HomeProvider>().loadProfile();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile updated successfully')),
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const Dashboard()),
      (route) => false,
    );
  }
}
