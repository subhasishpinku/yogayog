import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/history_service.dart';
import 'package:yogayog/dashboard/dashboard_scren.dart';
import 'package:yogayog/history/provider/history_provider.dart';
import 'package:provider/provider.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  int selectedFilter = 0;
  int selectedOrderTab = 0;
  int _visibleFilterCount = 4;
  String searchQuery = '';
  final searchController = TextEditingController();
  final Map<String, GlobalKey> _filterKeys = {};
  static const Color headerBlue = AppColors.primaryMain;
  static const Color headerDarkBlue = AppColors.primaryMain;

  static const Color green = Color(0xFF2DBE5B);
  static const Color greenLight = Color(0xFFE8F8EC);

  static const Color orange = Color(0xFFFF9800);
  static const Color orangeLight = Color(0xFFFFF3E0);

  static const Color blue = Color(0xFF202A8D);
  static const Color blueLight = Color(0xFFEFF0FF);

  static const Color greyText = Color(0xFF666666);
  static const Color lightGrey = Color(0xFFE9EBF1);
  static const Color pageBackground = Color(0xFFF4F4FA);
  static const black = AppColors.primaryMain;

  static const filters = <_HistoryFilter>[
    _HistoryFilter('All'),
    // _HistoryFilter('Local', 1),
    _HistoryFilter('Bike', 1, 2),
    _HistoryFilter('Truck', 1, 3),
    _HistoryFilter('National/Domestic', 4),
    // _HistoryFilter('International', 7),
    _HistoryFilter('Import', 7, 8),
    _HistoryFilter('Export', 7, 9),
  ];

  final shipments = const [
    _Shipment(
      'YCG-2025-00921',
      'Local Bike',
      'Jul 30, 2025',
      'Jodhpur Park',
      'Park Street, Kolkata',
      149,
      'In Transit',
      Icons.two_wheeler,
      Color(0xFFFFC400),
    ),
    _Shipment(
      'YCG-2025-00891',
      'National Express',
      'Jul 28, 2025',
      'Kolkata',
      'New Delhi',
      395,
      'Delivered',
      Icons.local_shipping,
      Color(0xFF62D746),
    ),
    _Shipment(
      'YCG-2025-00872',
      'National Standard',
      'Jul 26, 2025',
      'Kolkata',
      'Mumbai, MH',
      210,
      'Delivered',
      Icons.inventory_2_outlined,
      Color(0xFFD49A67),
    ),
    _Shipment(
      'YCG-2025-0047',
      'Intl Express',
      'Jul 25, 2025',
      'Kolkata',
      'London',
      980,
      'Delivered',
      Icons.flight,
      Color(0xFF55B8E8),
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadFilter(filters[selectedFilter]);
    });
  }

  void _loadFilter(_HistoryFilter filter) {
    context.read<HistoryProvider>().loadBookings(
      serviceId: filter.serviceId,
      subServiceId: filter.subServiceId,
    );
  }

  void _scrollToFilter(String label) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final context = _filterKeys[label]?.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          alignment: 0.5,
        );
      }
    });
  }

  List<_Shipment> get filteredShipments {
    if (selectedFilter == 1) {
      return shipments.where((x) => x.status == 'In Transit').toList();
    }
    if (selectedFilter == 2) {
      return shipments.where((x) => x.status == 'Delivered').toList();
    }
    return shipments;
  }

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
                _header(),
                // _orderTabs(),
                // _searchBox(),
                Padding(
                  padding: const EdgeInsets.only(left: 20, top: 20),
                  child: SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _visibleFilterCount < filters.length
                          ? _visibleFilterCount
                          : filters.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, index) {
                        final active = selectedFilter == index;
                        final label = filters[index].label;
                        return KeyedSubtree(
                          key: _filterKeys.putIfAbsent(label, GlobalKey.new),
                          child: GestureDetector(
                            onTap: () {
                              setState(() {
                                selectedFilter = index;
                                if (index == 3) {
                                  _visibleFilterCount = filters.length;
                                } else if (index < 3) {
                                  _visibleFilterCount = 4;
                                }
                              });
                              _loadFilter(filters[index]);
                              _scrollToFilter(label);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 15,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active
                                    ? const Color(0xFF3B47A2)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: active
                                      ? Colors.white
                                      : const Color(0xFF172786),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Expanded(child: _buildBookings()),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBookings() {
    final provider = context.watch<HistoryProvider>();
    if (provider.isLoading && provider.history == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (provider.errorMessage != null && provider.history == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              provider.errorMessage!,
              style: const TextStyle(color: Colors.red),
            ),
            TextButton(
              onPressed: provider.loadBookings,
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }
    final bookings =
        (selectedOrderTab == 0
                ? provider.currentOrders
                : provider.deliveredOrders)
            .where(
              (booking) => booking.orderNo.toLowerCase().contains(
                searchQuery.trim().toLowerCase(),
              ),
            )
            .toList();
    if (bookings.isEmpty) {
      return _emptyBookingsState();
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        _historySectionTitle(
          selectedOrderTab == 0 ? 'Current Orders' : 'Delivered Orders',
        ),
        ...bookings.map(_historyCardPadding),
      ],
    );
  }

  Widget _emptyBookingsState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.inventory_2_outlined, size: 58, color: Colors.black),
          const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Icon(Icons.circle_outlined, size: 25, color: Colors.black),
              const SizedBox(width: 10),
              ...List.generate(
                7,
                (_) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: const BoxDecoration(
                      color: Color(0xFF9EA6E8),
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.location_on, size: 45, color: blue),
            ],
          ),
          const SizedBox(height: 22),
          const Text(
            'No shipments yet',
            style: TextStyle(
              color: Colors.black,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Book your first pickup and follow it\nhere from door to door.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF73778B),
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          ElevatedButton(
            onPressed: () {
              Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const Dashboard()));
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 23, vertical: 13),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              'Book a shipment',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  Widget _searchBox() {
    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 20),
      child: Container(
        height: 46,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.04)),
        ),
        child: TextField(
          controller: searchController,
          onChanged: (value) => setState(() => searchQuery = value),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Search by order no.',
            hintStyle: const TextStyle(color: Colors.white54, fontSize: 13),
            prefixIcon: const Icon(
              Icons.search_rounded,
              color: Colors.white70,
              size: 21,
            ),
            suffixIcon: searchQuery.isEmpty
                ? null
                : IconButton(
                    onPressed: () {
                      searchController.clear();
                      setState(() => searchQuery = '');
                    },
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white54,
                      size: 19,
                    ),
                  ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              vertical: 13,
              horizontal: 4,
            ),
          ),
        ),
      ),
    );
  }

  Widget _orderTabs() {
    final provider = context.watch<HistoryProvider>();
    return Container(
      color: Colors.black,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),

      child: Row(
        children: [
          _orderTab(
            label: 'Current Orders',
            count: provider.currentOrders.length,
            index: 0,
          ),
          const SizedBox(width: 10),
          _orderTab(
            label: 'Delivered Orders',
            count: provider.deliveredOrders.length,
            index: 1,
          ),
        ],
      ),
    );
  }

  Widget _orderTab({
    required String label,
    required int count,
    required int index,
  }) {
    final selected = selectedOrderTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => selectedOrderTab = index),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 8),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? Colors.white : const Color(0xFF222222),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            '$label ($count)',
            style: TextStyle(
              color: selected
                  ? const Color.fromARGB(255, 56, 55, 55)
                  : Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ),
    );
  }

  Widget _historySectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9, top: 2),
      child: Text(
        title,
        style: const TextStyle(
          color: Color(0xFF172786),
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _historyCardPadding(Booking booking) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _bookingCard(booking),
    );
  }

  Widget _bookingCard(Booking item) {
    final delivered = item.status.toLowerCase() == 'delivered';
    return InkWell(
      onTap: () => _showBookingDetails(item),
      borderRadius: BorderRadius.circular(17),
      child: Container(
        padding: const EdgeInsets.all(16),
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
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF0FF),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.local_shipping,
                    color: delivered
                        ? const Color(0xFF62D746)
                        : const Color(0xFFFFC400),
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.orderNo,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      Text(
                        '${item.serviceName} - ${item.orderDate}',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusBadge(item.status),
              ],
            ),
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${item.pickupCity}  →  ${item.dropCity}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _showBookingDetails(item),
                    icon: const Icon(Icons.open_in_new_rounded, size: 15),
                    label: const Text('Details'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF172786),
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      visualDensity: VisualDensity.compact,
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '₹${item.amount.toStringAsFixed(2)}',
                  style: const TextStyle(
                    color: Color(0xFF172786),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  item.subServiceName,
                  style: const TextStyle(
                    color: Color(0xFF172786),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showBookingDetails(Booking item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Order Details',
          style: TextStyle(
            color: Color(0xFF172786),
            fontWeight: FontWeight.w800,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _detailRow('Order No.', item.orderNo),
              _detailRow('Order ID', item.orderId),
              _detailRow('Service', item.serviceName),
              _detailRow('Sub-service', item.subServiceName),
              _detailRow('Date', item.orderDate),
              _detailRow('Status', item.status),
              _detailRow('Pickup Name', item.pickupName),
              _detailRow('Pickup Address', item.pickupAddress),
              _detailRow('Pickup City', item.pickupCity),
              _detailRow('Pickup Mobile', item.pickupMobile),
              _detailRow('Drop Name', item.dropName),
              _detailRow('Drop Address', item.dropAddress),
              _detailRow('Drop City', item.dropCity),
              _detailRow('Drop Mobile', item.dropMobile),
              _detailRow('Amount', '₹${item.amount.toStringAsFixed(2)}'),
              _detailRow('Payment Mode', item.paymentMode),
              _detailRow('Payment Done', item.paymentDone ? 'Yes' : 'No'),
              _detailRow('Rider Name', item.riderName),
              _detailRow('Rider Mobile', item.riderMobile),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    final displayValue = value.trim().isEmpty ? '-' : value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(color: Colors.black87, fontSize: 13),
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: displayValue),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      // color: AppColors.primaryMain,
      padding: const EdgeInsets.fromLTRB(10, 2, 0, 10),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [headerBlue, headerDarkBlue],
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(24),
          bottomRight: Radius.circular(24),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Row(
            children: [
              // IconButton(
              //   onPressed: () => Navigator.pop(context),
              //   icon: const Icon(Icons.arrow_back, color: Colors.white),
              //   style: IconButton.styleFrom(
              //     backgroundColor: const Color(0xFF4D59A7),
              //   ),
              // ),
              // const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(left: 20),
                child: const Text(
                  'My Shipments',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,

                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Padding(
            padding: const EdgeInsets.only(left: 20),
            child: const Text(
              'All your past & active orders',
              style: TextStyle(color: Color(0xFFB7BCE0)),
            ),
          ),
          const SizedBox(height: 10),
          _searchBox(),
          const SizedBox(height: 10),
          _orderTabs(),
        ],
      ),
    );
  }

  Widget _shipmentCard(_Shipment item) {
    final delivered = item.status == 'Delivered';

    return Container(
      padding: const EdgeInsets.all(16),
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
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF0FF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(item.icon, color: item.color, size: 25),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.tracking,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                    Text(
                      item.service + ' - ' + item.date,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _statusBadge(item.status),
            ],
          ),
          const SizedBox(height: 13),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              item.from + '  ->  ' + item.to,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const Divider(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Rs ' + item.price.toString(),
                style: const TextStyle(
                  color: Color(0xFF172786),
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              TextButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        delivered
                            ? 'Receipt download started'
                            : 'Opening live tracking',
                      ),
                    ),
                  );
                },
                child: Text(
                  delivered ? 'Download Receipt' : 'Track Live ->',
                  style: const TextStyle(
                    color: Color(0xFF172786),
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status) {
    final delivered = status == 'Delivered';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: delivered ? const Color(0xFFE2F7E5) : const Color(0xFFFFF5D0),
        borderRadius: BorderRadius.circular(15),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: delivered ? const Color(0xFF23822E) : const Color(0xFF9C7600),
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _Shipment {
  const _Shipment(
    this.tracking,
    this.service,
    this.date,
    this.from,
    this.to,
    this.price,
    this.status,
    this.icon,
    this.color,
  );

  final String tracking;
  final String service;
  final String date;
  final String from;
  final String to;
  final int price;
  final String status;
  final IconData icon;
  final Color color;
}

class _HistoryFilter {
  const _HistoryFilter(this.label, [this.serviceId, this.subServiceId]);

  final String label;
  final int? serviceId;
  final int? subServiceId;
}
