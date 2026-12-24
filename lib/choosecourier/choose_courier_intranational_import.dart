import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yogayog/confirmorder/confirm_orderimport.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/national_service_import.dart';
import 'package:provider/provider.dart';
import 'package:yogayog/dashboard/dashboard_scren.dart';
import 'package:yogayog/internationalimport/provider/international_import_provider.dart';

class ChooseCourierInternationalImport extends StatefulWidget {
  const ChooseCourierInternationalImport({
    super.key,
    required this.approximateWeightKg,
    required this.volumetricWeightKg,
    this.rates,
    this.orderPayload = const {},
    this.isPostpaid = false,
    this.origin = 'Kolkata',
    this.destination = 'New Delhi',
  });

  final double approximateWeightKg;
  final double volumetricWeightKg;
  final String origin;
  final String destination;
  final NationalRateResponse? rates;
  final Map<String, dynamic> orderPayload;
  final bool isPostpaid;

  @override
  State<ChooseCourierInternationalImport> createState() =>
      _ChooseCourierInternationalImportState();
}

class _ChooseCourierInternationalImportState
    extends State<ChooseCourierInternationalImport> {
  String? selectedCourier;

  @override
  void initState() {
    super.initState();
    if (widget.isPostpaid) {
      unawaited(_createPostpaidOrder());
    }
  }

  Future<void> _createPostpaidOrder() async {
    final postpaidPayload = Map<String, dynamic>.from(widget.orderPayload)
      ..remove('payment_method')
      ..remove('payment_mode')
      ..remove('price');
    final provider = context.read<InternationalImportProvider>();
    final created = await provider.createPostpaidOrder(
      payload: postpaidPayload,
    );
    if (!mounted) return;
    if (created == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            provider.errorMessage ?? 'Unable to create post-paid order',
          ),
        ),
      );
      return;
    }
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => Dashboard()));
  }

  double get totalWeight {
    return widget.approximateWeightKg >= widget.volumetricWeightKg
        ? widget.approximateWeightKg
        : widget.volumetricWeightKg;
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
        body: SafeArea(
          child: Container(
            color:  const Color(0xFFF2F2F7),
            child: Column(
              children: [
                _header(),
                _shipmentSummary(),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${widget.rates?.rates.length ?? 3} options available',
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                            const Text(
                              'Cheapest first',
                              style: TextStyle(
                                color: Color(0xFF172786),
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
            
                        if (widget.rates != null &&
                            widget.rates!.rates.isNotEmpty) ...[
                          _courierCardFromRate(0),
                          if (widget.rates!.rates.length > 1) _otherCouriers(),
                        ] else ...[
                          _courierCard(
                            name: 'Delhivery',
                            code: 'DLVRY',
                            totalPrice: 298,
                            color: const Color(0xFFFF424A),
                            price: 'Rs 298',
                            delivery: 'Delivery in 3-4 days',
                            note: 'Real-time tracking included',
                            tags: const ['Door Pickup', 'Door Delivery'],
                            cheapest: true,
                          ),
                        ],
            
                        const SizedBox(height: 12),
                        _infoBanner(),
                      ],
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

  Widget _courierCardFromRate(int index) {
    final rate = widget.rates!.rates[index];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _courierCard(
        name: rate.carrierName,
        code: rate.serviceMode,
        totalPrice: rate.price,
        color: _courierColor(index),
        price: 'Rs ${rate.price.toStringAsFixed(2)}',
        delivery: rate.deliveryTime.isEmpty
            ? 'Delivery time unavailable'
            : rate.deliveryTime,
        note: widget.rates!.distance > 0
            ? 'Zone ${widget.rates!.zone} • ${widget.rates!.distance.toStringAsFixed(2)} km'
            : widget.rates!.zone.trim().isEmpty
            ? ''
            : 'Zone ${widget.rates!.zone}',
        tags: [rate.serviceMode, 'Prepaid', 'Door Pickup'],
        cheapest: index == 0,
      ),
    );
  }

  Widget _otherCouriers() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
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
          for (var index = 1; index < widget.rates!.rates.length; index++)
            _courierCardFromRate(index),
        ],
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      color: AppColors.primaryMain,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                onTap: () => Navigator.pop(context),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(.18),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.arrow_back, color: Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'Choose Courier',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${widget.origin} -> ${widget.destination} - '
            '${totalWeight.toStringAsFixed(1)} kg',
            style: const TextStyle(color: Color(0xFFB7BCE0), fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _shipmentSummary() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          const Text(
            'PACKAGE',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${totalWeight.toStringAsFixed(1)} kg - Express',
                  style: const TextStyle(
                    color: Color(0xFF172786),
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '${widget.origin} -> ${widget.destination}',
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Edit'),
          ),
        ],
      ),
    );
  }

  Widget _courierCard({
    required String name,
    required String code,
    required double totalPrice,
    required Color color,
    required String price,
    required String delivery,
    required String note,
    required List<String> tags,
    bool cheapest = false,
  }) {
    final isSelected = selectedCourier == name;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedCourier = name;
        });

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ConfirmOrderImport(
              courierName: name,
              courierCode: code,
              serviceName: 'Express',
              origin: widget.origin,
              destination: widget.destination,
              weightKg: totalWeight,
              total: totalPrice,
              deliveryDate: delivery,
              orderPayload: {...widget.orderPayload, 'price': totalPrice},
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF172786)
                : cheapest
                ? const Color(0xFFFFB800)
                : Colors.transparent,
            width: cheapest || isSelected ? 1.8 : 0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x15000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            if (cheapest)
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  color: const Color(0xFFFFC400),
                  child: const Text(
                    'CHEAPEST',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            const SizedBox(height: 2),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      code,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        delivery,
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  price,
                  style: const TextStyle(
                    color: Color(0xFF172786),
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: tags.map(_tag).toList(),
              ),
            ),
            const SizedBox(height: 4),
            const Divider(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    note,
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                  ),
                ),
                Text(
                  isSelected ? 'Selected' : 'Select ->',
                  style: const TextStyle(
                    color: Color(0xFF172786),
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

  Widget _tag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F8E8),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Color(0xFF23752E), fontSize: 11),
      ),
    );
  }

  Color _courierColor(int index) {
    const colors = [
      Color(0xFFFF424A),
      Color(0xFFFF6D12),
      Color(0xFF2345B7),
      Color(0xFF168A5B),
    ];
    return colors[index % colors.length];
  }

  Widget _infoBanner() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF0FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'All prices include 18% GST. Fuel surcharge and '
        'additional fees may apply.',
        style: TextStyle(color: Color(0xFF172786), fontSize: 12),
      ),
    );
  }
}
