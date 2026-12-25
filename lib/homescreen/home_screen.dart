import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:yogayog/bikescreen/blick_local_screem.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/disputes/disputes.dart';
import 'package:yogayog/history/history_screen.dart';
import 'package:yogayog/homescreen/home_provider.dart';
import 'package:yogayog/core/services/home_service.dart';
import 'package:provider/provider.dart';
import 'package:yogayog/internationalimport/internationalimport.dart';
import 'package:yogayog/paperworkrequired/paperwork_required.dart';
import 'package:yogayog/profile/profile_screen.dart';
import 'package:yogayog/profile/provider/profile_provider.dart';
import 'package:yogayog/mywallet/mywallet.dart';
import 'package:yogayog/OnboardingScreen/onboarding_screen.dart';
import 'package:yogayog/bikescreen/choose_bike_screen.dart';
import 'package:yogayog/reschedule/reschedule.dart';
import 'package:yogayog/shipmentdocument/shipment_document.dart';
import 'package:yogayog/truckscreen/choose_truck_screen.dart';
import 'package:yogayog/nationaldetails/national_details.dart';
import 'package:yogayog/internationaldetails/international_details.dart';
import 'package:yogayog/truckscreen/truck_local_screen.dart';
import 'package:yogayog/history/provider/history_provider.dart';
import 'package:yogayog/core/services/history_service.dart';
import 'package:yogayog/dashboard/dashboard_scren.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.onMoreTrack});

  final ValueChanged<String>? onMoreTrack;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _logoController;
  late final PageController _activeShipmentController;
  late final PageController _middleBannerController;
  Timer? _activeShipmentTimer;
  Timer? _middleBannerTimer;
  String _currentAddress = 'Fetching current location...';
  double? _currentLatitude;
  double? _currentLongitude;

  @override
  void initState() {
    super.initState();
    _logoController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _activeShipmentController = PageController(viewportFraction: .95);
    _middleBannerController = PageController(viewportFraction: .92);
    _activeShipmentTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_activeShipmentController.hasClients) return;

      final count = context
          .read<HistoryProvider>()
          .history
          ?.ordersToDisplay
          .take(5)
          .length;
      if (count == null || count < 2) return;

      final currentPage = _activeShipmentController.page?.round() ?? 0;
      final nextPage = (currentPage + 1) % count;
      _activeShipmentController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
    _middleBannerTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted || !_middleBannerController.hasClients) return;
      final count = context.read<HomeProvider>().middleBanners.length;
      if (count < 2) return;
      final currentPage = _middleBannerController.page?.round() ?? 0;
      final nextPage = (currentPage + 1) % count;
      _middleBannerController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<HomeProvider>().loadProfile();
      if (mounted) context.read<HomeProvider>().loadServices();
      if (mounted) context.read<HomeProvider>().loadMiddleBanners();
      if (mounted) context.read<HistoryProvider>().loadBookings();
      _loadCurrentLocation();
    });
  }

  @override
  void dispose() {
    _activeShipmentTimer?.cancel();
    _middleBannerTimer?.cancel();
    _logoController.dispose();
    _activeShipmentController.dispose();
    _middleBannerController.dispose();
    super.dispose();
  }

  Future<void> _loadCurrentLocation() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted)
          setState(() => _currentAddress = 'Location service is off');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted)
          setState(() => _currentAddress = 'Location permission not granted');
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      var address = 'Current location';
      final placemarks = await placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );
      if (placemarks.isNotEmpty) {
        final place = placemarks.first;
        final parts =
            [
                  place.name,
                  place.street,
                  place.subLocality,
                  place.locality,
                  place.subAdministrativeArea,
                  place.administrativeArea,
                  place.postalCode,
                  place.country,
                ]
                .whereType<String>()
                .map((part) => part.trim())
                .where((part) => part.isNotEmpty)
                .toList();
        address = parts.toSet().join(', ');
      }

      if (!mounted) return;
      setState(() {
        _currentAddress = address;
        _currentLatitude = position.latitude;
        _currentLongitude = position.longitude;
      });
    } catch (_) {
      if (mounted) setState(() => _currentAddress = 'Unable to fetch location');
    }
  }

  // static const blue = Color(0xFF202A8D);
  // static const yellow = Color(0xFFFFC400);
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
        backgroundColor: black,
        body: SafeArea(
          child: Container(
            color: Colors.white,
            child: Column(
              children: [
                _buildHeader(),
                _buildCategories(),

                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.only(bottom: 12),
                    children: [
                      _buildActiveShipment(),
                      _buildServices(),

                      _buildRecentShipmentsFromApi(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning 👋';
    if (hour < 17) return 'Good afternoon 👋';
    if (hour < 21) return 'Good evening 👋';
    return 'Good night 🌙';
  }

  Widget _buildHeader() {
    final profile = context.watch<HomeProvider>().profile;
    final profilePic = profile?.profilePic?.trim();
    final profileImageUrl = profilePic != null && profilePic.isNotEmpty
        ? (profilePic.startsWith('http')
              ? profilePic
              : 'https://courier.yogayog.net/$profilePic')
        : null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      decoration: const BoxDecoration(
        color: blue,
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(18),
          bottomRight: Radius.circular(18),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Align(
                      alignment: Alignment.topLeft,
                      child: AnimatedBuilder(
                        animation: _logoController,
                        builder: (context, child) {
                          final animationValue = _logoController.value;
                          return Opacity(
                            opacity: 0.92 + (animationValue * 0.08),
                            child: Transform.scale(
                              scale: 0.97 + (animationValue * 0.03),
                              alignment: Alignment.topLeft,
                              child: child,
                            ),
                          );
                        },
                        child: SizedBox(
                          width: 90,
                          height: 50,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: Image.asset(
                              'assets/images/logo.png',
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (profile?.email.isNotEmpty == true ||
                        profile?.mobile.isNotEmpty == true) ...[
                      const SizedBox(width: 5),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (profile?.email.isNotEmpty == true)
                              Text(
                                profile!.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                ),
                              ),
                            if (profile?.mobile.isNotEmpty == true)
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      profile!.mobile,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  TextButton(
                                    onPressed: () {
                                      showDialog<void>(
                                        context: context,
                                        builder: (dialogContext) {
                                          final profileAddress = [
                                            if (profile?.address?.isNotEmpty == true)
                                              profile!.address!,
                                            if (profile?.city?.isNotEmpty == true)
                                              profile!.city!,
                                            if (profile?.pin?.isNotEmpty == true)
                                              profile!.pin!,
                                            if (profile?.state?.isNotEmpty == true)
                                              profile!.state!,
                                          ].join(' - ');
                                          final profilePic = profile?.profilePic
                                              ?.trim();
                                          final profileImageUrl =
                                              profilePic != null &&
                                                  profilePic.isNotEmpty
                                              ? (profilePic.startsWith('http')
                                                    ? profilePic
                                                    : 'https://courier.yogayog.net/$profilePic')
                                              : null;

                                          Widget infoRow(
                                            IconData icon,
                                            String label,
                                            String value,
                                          ) {
                                            return Padding(
                                              padding: const EdgeInsets.only(
                                                bottom: 12,
                                              ),
                                              child: Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Container(
                                                    width: 34,
                                                    height: 34,
                                                    decoration: BoxDecoration(
                                                      color: blue.withValues(
                                                        alpha: 0.10,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                    ),
                                                    child: Icon(
                                                      icon,
                                                      color: blue,
                                                      size: 18,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          label,
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .grey,
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          value.isEmpty
                                                              ? 'Not available'
                                                              : value,
                                                          style:
                                                              const TextStyle(
                                                                color: Colors
                                                                    .black87,
                                                                fontSize: 13,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            );
                                          }

                                          return AlertDialog(
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(22),
                                            ),
                                            insetPadding:
                                                const EdgeInsets.symmetric(
                                                  horizontal: 22,
                                                ),
                                            titlePadding:
                                                const EdgeInsets.fromLTRB(
                                                  22,
                                                  22,
                                                  22,
                                                  8,
                                                ),
                                            contentPadding:
                                                const EdgeInsets.fromLTRB(
                                                  22,
                                                  8,
                                                  22,
                                                  0,
                                                ),
                                            title: Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 22,
                                                  backgroundColor: yellow,
                                                  backgroundImage:
                                                      profileImageUrl == null
                                                      ? null
                                                      : NetworkImage(
                                                          profileImageUrl,
                                                        ),
                                                  child: profileImageUrl == null
                                                      ? Text(
                                                          profile?.initials ?? 'U',
                                                          style: const TextStyle(
                                                            color: blue,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        )
                                                      : null,
                                                ),
                                                const SizedBox(width: 12),
                                                const Expanded(
                                                  child: Text(
                                                    'Profile Details',
                                                    style: TextStyle(
                                                      fontSize: 19,
                                                      fontWeight: FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            content: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Divider(height: 18),
                                                infoRow(
                                                  Icons.person_outline,
                                                  'Name',
                                                  profile?.name ?? '',
                                                ),
                                                infoRow(
                                                  Icons.phone_outlined,
                                                  'Phone',
                                                  profile?.mobile ?? '',
                                                ),
                                                infoRow(
                                                  Icons.email_outlined,
                                                  'Email',
                                                  profile?.email ?? '',
                                                ),
                                                infoRow(
                                                  Icons.home_outlined,
                                                  'Profile address',
                                                  profileAddress,
                                                ),
                                                infoRow(
                                                  Icons.my_location_outlined,
                                                  'Current address',
                                                  _currentAddress,
                                                ),
                                              ],
                                            ),
                                            actions: [
                                              FilledButton(
                                                onPressed: () =>
                                                    Navigator.pop(dialogContext),
                                                style: FilledButton.styleFrom(
                                                  backgroundColor: blue,
                                                  foregroundColor: Colors.white,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.circular(10),
                                                  ),
                                                ),
                                                child: const Text('Close'),
                                              ),
                                            ],
                                          );
                                        },
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      padding: EdgeInsets.zero,
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Icon(
                                      Icons.visibility_outlined,
                                      size: 17,
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // InkWell(
                      //   onTap: () {
                      //     Navigator.push(
                      //       context,
                      //       MaterialPageRoute(builder: (_) => const MyWallet()),
                      //     );
                      //   },
                      //   borderRadius: BorderRadius.circular(18),
                      //   child: const CircleAvatar(
                      //     radius: 18,
                      //     backgroundColor: yellow,
                      //     child: Icon(
                      //       Icons.account_balance_wallet,
                      //       color: blue,
                      //     ),
                      //   ),
                      // ),
                      // const SizedBox(width: 10),
                      InkWell(
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const ProfileScreen(),
                            ),
                          );
                        },
                        borderRadius: BorderRadius.circular(18),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: yellow,
                              backgroundImage: profileImageUrl == null
                                  ? null
                                  : NetworkImage(profileImageUrl),
                              child: profileImageUrl == null
                                  ? Text(
                                      profile?.initials ?? 'U',
                                      style: const TextStyle(
                                        color: blue,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              profile?.name.isNotEmpty == true
                                  ? profile!.name
                                  : 'Loading...',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // const SizedBox(width: 10),
                      // SizedBox(
                      //   width: 50,
                      //   child: ElevatedButton.icon(
                      //     onPressed: _logout,
                      //     // icon: const Icon(Icons.logout, size: 12),
                      //     label: const Text(
                      //       'Logout',
                      //       style: TextStyle(fontSize: 10),
                      //     ),
                      //     style: ElevatedButton.styleFrom(
                      //       backgroundColor: yellow,
                      //       foregroundColor: blue,
                      //       elevation: 0,
                      //       padding: const EdgeInsets.symmetric(vertical: 2),
                      //       shape: RoundedRectangleBorder(
                      //         borderRadius: BorderRadius.circular(10),
                      //       ),
                      //     ),
                      //   ),
                      // ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // const SizedBox(height: 10),

          // Transform.translate(
          //   offset: const Offset(0, -10),
          //   child: Row(
          //     children: [
          //       Expanded(
          //         child: Column(
          //           crossAxisAlignment: CrossAxisAlignment.start,
          //           children: [
          //             // Row(
          //             //   children: [
          //             //     Text(
          //             //       profile?.name.isNotEmpty == true
          //             //           ? profile!.name
          //             //           : 'Loading...',
          //             //       maxLines: 1,
          //             //       overflow: TextOverflow.ellipsis,
          //             //       style: const TextStyle(
          //             //         color: Colors.white,
          //             //         fontSize: 18,
          //             //         fontWeight: FontWeight.bold,
          //             //       ),
          //             //     ),
          //             //   ],
          //             // ),
          //             // const SizedBox(width: 5),
          //             // if (profile?.mobile.isNotEmpty == true) ...[
          //             //   const SizedBox(height: 2),
          //             //   Text(
          //             //     profile!.mobile,
          //             //     style: const TextStyle(
          //             //       color: Colors.white70,
          //             //       fontSize: 12,
          //             //     ),
          //             //   ),
          //             // ],
          //             if (profile?.address?.isNotEmpty == true ||
          //                 profile?.city?.isNotEmpty == true ||
          //                 profile?.pin?.isNotEmpty == true ||
          //                 profile?.state?.isNotEmpty == true) ...[
          //               const SizedBox(height: 2),
          //               Text(
          //                 'Profile address: ${[if (profile?.address?.isNotEmpty == true) profile!.address!, if (profile?.city?.isNotEmpty == true) profile!.city!, if (profile?.pin?.isNotEmpty == true) profile!.pin!, if (profile?.state?.isNotEmpty == true) profile!.state!].join(' - ')}',
          //                 overflow: TextOverflow.ellipsis,
          //                 style: const TextStyle(
          //                   color: Colors.white70,
          //                   fontSize: 12,
          //                 ),
          //               ),
          //             ],
          //             const SizedBox(height: 3),
          //             Row(
          //               children: [
          //                 // const Icon(
          //                 //   Icons.my_location,
          //                 //   color: yellow,
          //                 //   size: 13,
          //                 // ),
          //                 // const SizedBox(width: 4),
          //                 Expanded(
          //                   child: Column(
          //                     crossAxisAlignment: CrossAxisAlignment.start,
          //                     children: [
          //                       // const Text(
          //                       //   'Current address:',
          //                       //   style: TextStyle(
          //                       //     color: Colors.white54,
          //                       //     fontSize: 10,
          //                       //     fontWeight: FontWeight.w600,
          //                       //   ),
          //                       // ),
          //                       Text(
          //                         _currentLatitude != null &&
          //                                 _currentLongitude != null
          //                             ? 'Current address: $_currentAddress · '
          //                                   'Lat: ${_currentLatitude!.toStringAsFixed(6)} · '
          //                                   'Lng: ${_currentLongitude!.toStringAsFixed(6)}'
          //                             : _currentAddress,
          //                         maxLines: 2,
          //                         overflow: TextOverflow.ellipsis,
          //                         style: const TextStyle(
          //                           color: Colors.white70,
          //                           fontSize: 11,
          //                         ),
          //                       ),
          //                     ],
          //                   ),
          //                 ),
          //               ],
          //             ),
          //           ],
          //         ),
          //       ),
          //     ],
          //   ),
          // ),
          // const SizedBox(height: 5),

          // TextField(
          //   decoration: InputDecoration(
          //     hintText: 'Book a delivery or track...',
          //     hintStyle: const TextStyle(color: Colors.white54),
          //     prefixIcon: const Icon(Icons.search, color: Colors.white54),
          //     filled: true,
          //     fillColor: Colors.white.withOpacity(.15),
          //     border: OutlineInputBorder(
          //       borderRadius: BorderRadius.circular(10),
          //       borderSide: BorderSide.none,
          //     ),
          //   ),
          // ),
        ],
      ),
    );
  }

  Widget _buildCategories() {
    return SizedBox(
      height: 104,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _Category(
            icon: '🏍️',
            title: 'Bike',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BikeLocalScreen()),
            ),
          ),
          _Category(
            icon: '🚚',
            title: 'Truck',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TruckLocalScreen()),
            ),
          ),
          _Category(
            icon: '🚛',
            title: 'National',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NationalDetails()),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _Category(
              icon: '🌍',
              title: "International\nExport",
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InternationalDetails()),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _Category(
              icon: '🌍',
              title: "International\nImport",
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InternationalImport()),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _logout() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log Out'),
        content: const Text('Are you sure you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              final provider = context.read<ProfileProvider>();
              final loggedOut = await provider.logout();
              if (!mounted) return;

              if (!loggedOut) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(provider.errorMessage ?? 'Unable to log out'),
                  ),
                );
                return;
              }

              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (_) => const OnboardingScreen()),
                (_) => false,
              );
            },
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveShipment() {
    final history = context.watch<HistoryProvider>();

    if (history.isLoading) {
      return const SizedBox(
        height: 130,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final bookings = history.history?.ordersToDisplay.take(5).toList() ?? [];
    if (bookings.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 120,
      child: PageView.builder(
        itemCount: bookings.length,
        controller: _activeShipmentController,
        itemBuilder: (context, index) {
          final booking = bookings[index];
          final route = [
            booking.pickupCity,
            booking.dropCity,
          ].where((city) => city.trim().isNotEmpty).join(' → ');
          final status = booking.status.isEmpty ? 'Processing' : booking.status;

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 6),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: blue,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Active Shipment',
                          style: TextStyle(color: Colors.white60, fontSize: 11),
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                booking.orderNo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            SizedBox(
                              width: 52,
                              child: _activeShipmentButton(
                                'Modify',
                                yellow,
                                blue,
                                // () {
                                //   _showTrackingDialog(booking: booking);
                                // },
                                () => _showShipmentAction('Modify', booking),
                              ),
                            ),
                            const SizedBox(width: 4),
                            SizedBox(
                              width: 62,
                              child: _activeShipmentButton(
                                'Reschedule',
                                yellow,
                                blue,
                                () => _showRescheduleAction(
                                  'Reschedule',
                                  booking,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '• $status${route.isEmpty ? '' : ' - $route'}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: yellow, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
                // const SizedBox(height: 8),
                // Row(
                //   children: [
                //     Expanded(
                //       child: _activeShipmentButton(
                //         'Track Live',
                //         yellow,
                //         blue,
                //         _showTrackingDialog,
                //       ),
                //     ),
                //   ],
                // ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _activeShipmentButton(
    String label,
    Color backgroundColor,
    Color foregroundColor,
    VoidCallback onPressed,
  ) {
    return ElevatedButton(
      onPressed: onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        elevation: 0,
        padding: const EdgeInsets.symmetric(vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  void _showShipmentAction(String action, Booking booking) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Disputes(
          orderNo: booking.orderNo,
          serviceName: booking.serviceName,
          subServiceName: booking.subServiceName,
          orderDate: booking.orderDate,
          pickupCity: booking.pickupCity,
          dropCity: booking.dropCity,
          status: booking.status,
          amount: booking.amount,
        ),
      ),
    );
  }

  void _showRescheduleAction(String action, Booking booking) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Reschedule(booking: booking, amount: booking.amount),
      ),
    );
  }

  Future<void> _showTrackingDialog({Booking? booking}) async {
    final awbController = TextEditingController();
    final awb = await showDialog<String>(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Track your order',
                  style: TextStyle(
                    color: blue,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Enter your AWB or order number to view live status.',
                  style: TextStyle(color: Colors.black54, fontSize: 13),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: awbController,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  decoration: InputDecoration(
                    labelText: 'AWB / Order number',
                    hintText: 'e.g. 1222000020',
                    prefixIcon: const Icon(Icons.local_shipping_outlined),
                    filled: true,
                    fillColor: const Color(0xFFF5F7FB),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        FocusScope.of(dialogContext).unfocus();
                        final value = awbController.text.trim();
                        if (value.isNotEmpty)
                          Navigator.pop(dialogContext, value);
                      },
                      icon: const Icon(Icons.search, size: 17),
                      label: const Text('Track order'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: blue,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    // The dialog route is still finishing its close animation when
    // showDialog returns. Dispose after that animation so TextField does not
    // try to rebuild with an already-disposed controller.
    Future<void>.delayed(const Duration(milliseconds: 300), () {
      awbController.dispose();
    });

    if (!mounted || awb == null || awb.isEmpty) return;
    _loadTrackingDetails(awb, booking: booking);
  }

  Future<void> _loadTrackingDetails(String awb, {Booking? booking}) async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          const Center(child: CircularProgressIndicator(color: yellow)),
    );

    try {
      final tracking = await context.read<HomeProvider>().trackOrder(awb);
      if (!mounted) return;
      Navigator.of(context).pop();
      _showTrackingDetails(tracking, booking: booking);
    } on HomeException catch (error) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to track this order.')),
      );
    }
  }

  void _showTrackingDetails(TrackOrderData tracking, {Booking? booking}) {
    final date = _trackingDate(tracking.lastUpdated);

    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Colors.white,
        insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        child: SingleChildScrollView(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 18),
                decoration: const BoxDecoration(
                  color: blue,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(22),
                    topRight: Radius.circular(22),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on, color: yellow),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Order Tracking',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Text(
                  'Order Information',
                  style: TextStyle(
                    color: blue,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF7F8FA),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Color(0xFFE8EBF2)),
                ),
                child: Wrap(
                  runSpacing: 16,
                  children: [
                    _trackingInfo('Order ID', tracking.orderId),
                    _trackingInfo('Date', date),
                    _trackingInfo(
                      'Amount',
                      '₹${tracking.value.toStringAsFixed(2)}',
                    ),
                    _trackingInfo('Recipient', tracking.customerName),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              const Padding(
                padding: EdgeInsets.only(left: 20),
                child: Text(
                  'Tracking History',
                  style: TextStyle(
                    color: blue,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              ...tracking.timeline.reversed.toList().asMap().entries.map((
                entry,
              ) {
                final event = entry.value;
                final isLast = entry.key == tracking.timeline.length - 1;
                return _trackingEvent(
                  _formatTrackingStatus(event.status),
                  'Status was: ${_formatTrackingStatus(event.status)}',
                  _trackingDate(event.createdAt),
                  _trackingTime(event.createdAt),
                  isLast: isLast,
                );
              }),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(dialogContext);
                      if (booking != null &&
                          tracking.status.toLowerCase().contains('deliver')) {
                        _showShipmentAction('Modify', booking);
                      }
                      // else if (widget.onMoreTrack != null) {
                      //   final onMoreTrack = widget.onMoreTrack!;
                      //   onMoreTrack(tracking.orderId);
                      // }
                      else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => Dashboard(
                              initialPageIndex: 1,
                              initialTrackingNumber: tracking.orderId,
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.open_in_new, size: 18),
                    label: const Text('More Track'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: blue,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _trackingDate(String raw) {
    final parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (parsed == null) return raw.isEmpty ? '-' : raw;
    return '${parsed.day}/${parsed.month}/${parsed.year}';
  }

  String _trackingTime(String raw) {
    final parsed = DateTime.tryParse(raw.replaceFirst(' ', 'T'));
    if (parsed == null) return raw.isEmpty ? '-' : raw;
    final hour = parsed.hour == 0
        ? 12
        : (parsed.hour > 12 ? parsed.hour - 12 : parsed.hour);
    final minute = parsed.minute.toString().padLeft(2, '0');
    final suffix = parsed.hour >= 12 ? 'PM' : 'AM';
    return '$hour:$minute $suffix';
  }

  String _formatTrackingStatus(String status) {
    if (status.trim().isEmpty) return 'UNKNOWN';
    return status
        .split('_')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ')
        .toUpperCase();
  }

  Widget _trackingInfo(String label, String value) {
    return SizedBox(
      width: 120,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _trackingEvent(
    String title,
    String subtitle,
    String date,
    String time, {
    bool isLast = false,
  }) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: blue,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(width: 2, color: Colors.grey.shade300),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SizedBox(
                      width: 76,
                      child: Text(
                        '$date\n$time',
                        maxLines: 2,
                        overflow: TextOverflow.visible,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 10,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildServices() {
    final home = context.watch<HomeProvider>();
    final services = home.services;

    return Column(
      children: [
        _sectionTitle('Our Services', ''),

        _buildMiddleBanners(),
        SizedBox(height: 12),
        SizedBox(
          height: 145,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            children: [
              if (services.isNotEmpty)
                ...services.map(
                  (service) => _ServiceCard(
                    icon: service.icon,
                    title: service.name,
                    subtitle: service.description,
                    price: 'From ₹${service.price}',
                    onTap: _serviceTapFor(service.name),
                  ),
                )
              else ...[
                _ServiceCard(
                  icon: '🏍️',
                  title: 'Local – Bike',
                  subtitle: 'Within city',
                  price: 'From ₹49',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const BikeLocalScreen()),
                  ),
                ),
                _ServiceCard(
                  icon: '🚚',
                  title: 'Local – Truck',
                  subtitle: 'Within city',
                  price: 'From ₹399',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TruckLocalScreen()),
                  ),
                ),
                _ServiceCard(
                  icon: '🚛',
                  title: 'National',
                  subtitle: 'Pan-India',
                  price: 'From ₹89/kg',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const NationalDetails()),
                  ),
                ),
                _ServiceCard(
                  icon: '🌍',
                  title: "Int'l Import",
                  subtitle: 'Worldwide',
                  price: 'From ₹499',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const InternationalImport(),
                    ),
                  ),
                ),
                _ServiceCard(
                  icon: '✈️',
                  title: "Int'l Export",
                  subtitle: 'Worldwide',
                  price: 'From ₹599',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const InternationalDetails(),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMiddleBanners() {
    final banners = context.watch<HomeProvider>().middleBanners;
    if (banners.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: SizedBox(
        height: 150,
        child: PageView.builder(
          controller: _middleBannerController,
          itemCount: banners.length,
          itemBuilder: (context, index) {
            final banner = banners[index];
            final imageUrl = banner.imageUrl.trim();
            return Container(
              width: MediaQuery.sizeOf(context).width - 28,
              margin: const EdgeInsets.symmetric(horizontal: 5),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: const Color(0xFF111111),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    imageUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: Color(0xFF111111),
                      child: Icon(
                        Icons.image_not_supported_outlined,
                        color: Colors.white54,
                      ),
                    ),
                    loadingBuilder: (context, child, progress) =>
                        progress == null
                        ? child
                        : const Center(
                            child: CircularProgressIndicator(
                              valueColor: AlwaysStoppedAnimation<Color>(yellow),
                            ),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildInternationalServices() {
    return SizedBox(
      height: 145,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          _ServiceCard(
            icon: '🌍',
            title: "Int'l Import",
            subtitle: 'Worldwide',
            price: 'From ₹499',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const InternationalImport()),
            ),
          ),
          _ServiceCard(
            icon: '✈️',
            title: "Int'l Export",
            subtitle: 'Worldwide',
            price: 'From ₹599',
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const InternationalDetails()),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentShipmentsFromApi() {
    final history = context.watch<HistoryProvider>();

    return Column(
      children: [
        _sectionTitle(
          'Recent Shipments',
          '',
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const HistoryScreen()),
          ),
        ),
        if (history.isLoading)
          const Padding(
            padding: EdgeInsets.all(20),
            child: CircularProgressIndicator(),
          )
        else if (history.errorMessage != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              history.errorMessage!,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          )
        else if (history.history == null ||
            history.history!.ordersToDisplay.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              'No recent shipments found.',
              style: TextStyle(color: Colors.grey, fontSize: 13),
            ),
          )
        else
          ...history.history!.ordersToDisplay.map(_bookingTile),
      ],
    );
  }

  VoidCallback? _serviceTapFor(String name) {
    final normalizedName = name.toLowerCase();

    if (normalizedName.contains('import')) {
      return () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const InternationalImport()),
      );
    }
    if (normalizedName.contains('export')) {
      return () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const InternationalDetails()),
      );
    }
    if (normalizedName.contains('national')) {
      return () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NationalDetails()),
      );
    }
    if (normalizedName.contains('bike')) {
      return () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const BikeLocalScreen()),
      );
    }
    if (normalizedName.contains('truck')) {
      return () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const TruckLocalScreen()),
      );
    }
    return null;
  }

  Widget _bookingTile(Booking booking) {
    final route = [
      booking.pickupCity,
      booking.dropCity,
    ].where((city) => city.trim().isNotEmpty).join(' → ');
    final details = [
      booking.orderId.isEmpty ? booking.orderNo : booking.orderId,
      booking.orderDate,
    ].where((value) => value.trim().isNotEmpty).join(' · ');

    final displayStatus = booking.status.trim().toLowerCase() == 'created'
        ? 'Track'
        : (booking.status.isEmpty ? 'Processing' : booking.status);

    return _shipment(
      _bookingIcon(booking.serviceName),
      route.isEmpty ? 'Shipment' : route,
      details.isEmpty ? booking.subServiceName : details,
      displayStatus,
      booking.orderNo,
      booking.id,
      booking.serviceName,
    );
  }

  String _bookingIcon(String serviceName) {
    final service = serviceName.toLowerCase();
    if (service.contains('bike')) return '🏍️';
    if (service.contains('truck')) return '🚚';
    if (service.contains('international') || service.contains('export')) {
      return '✈️';
    }
    return '🚛';
  }

  Widget _buildRecentShipments() {
    return Column(
      children: [
        _sectionTitle('Recent Shipments', 'See all'),
        _shipment('🚚', 'New Delhi', 'YCG-2025-00891 · Jul 28', 'In Transit'),
        _shipment('📦', 'Mumbai, MH', 'YCG-2025-00872 · Jul 26', 'Delivered'),
      ],
    );
  }

  Widget _sectionTitle(String title, String action, {VoidCallback? onTap}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const Spacer(),
          InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
              child: Text(
                action,
                style: const TextStyle(
                  color: blue,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _shipment(
    String icon,
    String location,
    String number,
    String status, [
    String? trackingId,
    int? id,
    String? serviceName,
  ]) {
    final isDelivered = status.toLowerCase().contains('delivered');
    final isTransit = status.toLowerCase().contains('transit');
    final statusColor = isDelivered
        ? const Color(0xFF08743D)
        : isTransit
        ? const Color(0xFFB36A00)
        : blue;

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x10000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE9F3FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(icon, style: const TextStyle(fontSize: 23)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        number,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF7B8493),
                          fontSize: 11,
                        ),
                      ),
                    ),
                    if (status.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      ElevatedButton(
                        onPressed: () =>
                            widget.onMoreTrack?.call(trackingId ?? number),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: yellow,
                          foregroundColor: blue,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: const Text(
                          'Track',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      FadeTransition(
                        opacity: Tween<double>(
                          begin: .55,
                          end: 1.0,
                        ).animate(_logoController),
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ShipmentDocument(
                                  orderId: trackingId ?? number,
                                  shipmentType: serviceName ?? '',
                                  id: id ?? 0,
                                ),
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: blue,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 5,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            'Upload',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (status.isEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Category extends StatelessWidget {
  final String icon;
  final String title;
  final VoidCallback onTap;

  const _Category({
    required this.icon,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 23,
              backgroundColor: const Color(0xFFE9EDFF),
              child: Text(icon, style: const TextStyle(fontSize: 20)),
            ),
            const SizedBox(height: 6),
            Flexible(
              child: Text(
                title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ServiceCard extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  final String price;
  final VoidCallback? onTap;

  const _ServiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.price,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 120,
        margin: const EdgeInsets.only(right: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 5)],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 24)),
            const SizedBox(height: 8),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.grey, fontSize: 10),
            ),
            const Spacer(),
            Text(
              price,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFF202A8D),
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
