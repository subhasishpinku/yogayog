import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/home_service.dart';
import 'package:yogayog/homescreen/home_provider.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _mobileController = TextEditingController();
  final _accountTypeController = TextEditingController();
  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _pinController = TextEditingController();
  final _stateController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  XFile? _profileImage;
  bool _filled = false;
  int _currentStep = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeProvider>().loadProfile();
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
              onVerify: () => _showVerifyMessage('Email'),
              keyboardType: TextInputType.emailAddress,
            ),
            _fieldWithVerify(
              'MOBILE NUMBER',
              _mobileController,
              'Mobile number',
              onVerify: () => _showVerifyMessage('Mobile number'),
              keyboardType: TextInputType.phone,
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
              onPressed: onVerify,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primaryButton,
                foregroundColor: AppColors.primaryMain,
                elevation: 0,
                padding: const EdgeInsets.symmetric(horizontal: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                'VERIFY',
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ],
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

  void _saveProfile() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Profile changes are ready to save.')),
    );
  }
}
