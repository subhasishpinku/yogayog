import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yogayog/Payment/Payment_wallet_national_Screen.dart';
import 'package:yogayog/Payment/payment_national_screen.dart';
import 'package:yogayog/Payment/payment_screen.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/core/services/viewledger_service.dart';

class ConfirmOrder extends StatefulWidget {
  const ConfirmOrder({
    super.key,
    this.courierName = 'Delhivery',
    this.courierCode = 'DLVRY',
    this.serviceName = 'Express',
    this.origin = '',
    this.destination = '',
    this.receiverName = '',
    this.weightKg = 5.2,
    this.freight = 215,
    this.fuelSurcharge = 18,
    this.gst = 65,
    this.total = 298,
    this.deliveryDate = 'Delivery in 3-4 days',
    this.orderPayload = const {},
    this.onDropDetailsRequired,
  });

  final String courierName;
  final String courierCode;
  final String serviceName;
  final String origin;
  final String destination;
  final String receiverName;
  final double weightKg;
  final double freight;
  final double fuelSurcharge;
  final double gst;
  final double total;
  final String deliveryDate;
  final Map<String, dynamic> orderPayload;
  final VoidCallback? onDropDetailsRequired;

  @override
  State<ConfirmOrder> createState() => _ConfirmOrderState();
}

class _ConfirmOrderState extends State<ConfirmOrder> {
  final instructionController = TextEditingController();
  late final TextEditingController _dropNameController;
  late final TextEditingController _dropPhoneController;
  late final TextEditingController _dropHouseController;
  bool _isCheckingWallet = false;
  Timer? _dropDetailsTimer;
  bool _dropDetailsRedirected = false;

  String get _displayServiceName {
    final code = widget.courierCode.trim();
    final normalizedCode = code.toLowerCase();
    return normalizedCode == 'express' || normalizedCode == 'surface'
        ? code
        : widget.serviceName;
  }

  bool get _hasValidChargeBreakdown =>
      (widget.freight + widget.fuelSurcharge + widget.gst - widget.total).abs() <
      0.01;

  double get _displayFreight =>
      _hasValidChargeBreakdown ? widget.freight : widget.total;

  double get _displayFuelSurcharge =>
      _hasValidChargeBreakdown ? widget.fuelSurcharge : 0;

  double get _displayGst => _hasValidChargeBreakdown ? widget.gst : 0;

  Map<String, dynamic> get _pickup {
    final value = widget.orderPayload['pickup'];
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  Map<String, dynamic> get _drop {
    final value = widget.orderPayload['drop'];
    return value is Map ? Map<String, dynamic>.from(value) : {};
  }

  String _value(Map<String, dynamic> data, String key) {
    return data[key]?.toString().trim() ?? '';
  }

  String _locationText(Map<String, dynamic> data, String fallback) {
    final house = _value(data, 'house_numb').isNotEmpty
        ? _value(data, 'house_numb')
        : _value(data, 'house_no');
    final parts = [
      house,
      _value(data, 'address'),
      _value(data, 'city'),
      _value(data, 'district'),
      _value(data, 'state'),
      _value(data, 'pincode').isNotEmpty
          ? 'PIN ${_value(data, 'pincode')}'
          : _value(data, 'pin').isNotEmpty
          ? 'PIN ${_value(data, 'pin')}'
          : '',
    ].where((part) => part.isNotEmpty).toList();
    return parts.isEmpty ? fallback : parts.join(', ');
  }

  @override
  void initState() {
    super.initState();
    final drop = _drop;
    _dropNameController = TextEditingController(
      text: _value(drop, 'name').isNotEmpty
          ? _value(drop, 'name')
          : widget.receiverName,
    );
    _dropPhoneController = TextEditingController(text: _value(drop, 'mobile'));
    _dropHouseController = TextEditingController(
      text: _value(drop, 'house_no').isNotEmpty
          ? _value(drop, 'house_no')
          : _value(drop, 'house_numb'),
    );
    final hasMissingDropDetails =
        _dropNameController.text.trim().isEmpty ||
        _dropPhoneController.text.trim().isEmpty ||
        _dropHouseController.text.trim().isEmpty;
    if (hasMissingDropDetails) {
      _dropDetailsTimer = Timer(const Duration(seconds: 5), () {
        unawaited(_returnToDropDetails());
      });
    }
  }

  @override
  void dispose() {
    _dropDetailsTimer?.cancel();
    instructionController.dispose();
    _dropNameController.dispose();
    _dropPhoneController.dispose();
    _dropHouseController.dispose();
    super.dispose();
  }

  void _showValidationMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _proceedToPayment() async {
    if (_isCheckingWallet) return;

    final dropName = _dropNameController.text.trim();
    final dropPhone = _dropPhoneController.text.trim();
    final dropHouseNo = _dropHouseController.text.trim();

    if (dropName.isEmpty || dropPhone.isEmpty || dropHouseNo.isEmpty) {
      await _returnToDropDetails();
      return;
    }

    if (dropName.isEmpty) {
      _showValidationMessage('Please enter Drop Name');
      return;
    }
    if (dropPhone.isEmpty) {
      _showValidationMessage('Please enter Drop Phone Number');
      return;
    }
    if (!RegExp(r'^[0-9]{10}$').hasMatch(dropPhone)) {
      _showValidationMessage('Please enter a valid 10-digit phone number');
      return;
    }
    if (dropHouseNo.isEmpty) {
      _showValidationMessage('Please enter Drop House No');
      return;
    }

    final dropValue = widget.orderPayload['drop'];
    final drop = dropValue is Map
        ? Map<String, dynamic>.from(dropValue)
        : <String, dynamic>{};
    drop['name'] = dropName;
    drop['mobile'] = dropPhone;
    // The domestic order payload uses house_no. Keep house_numb in sync for
    // flows that use that legacy key.
    drop['house_no'] = dropHouseNo;
    drop['house_numb'] = dropHouseNo;
    widget.orderPayload['drop'] = drop;

    setState(() => _isCheckingWallet = true);

    final orderPayload = <String, dynamic>{
      ...widget.orderPayload,
      'price': widget.total,
    };

    try {
      final ledger = await ViewledgerService().getLedger();
      if (!mounted) return;

      if (ledger.currentBalance >= widget.total) {
        orderPayload['payment_method'] = 'WALLET';
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentWalletNationalScreen(
              amount: widget.total,
              currentBalance: ledger.currentBalance,
              orderPayload: orderPayload,
            ),
          ),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PaymentNationalScreen(
              amount: widget.total,
              orderPayload: orderPayload,
            ),
          ),
        );
      }
    } on ViewledgerException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${error.message}. Opening payment.')),
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentNationalScreen(
            amount: widget.total,
            orderPayload: orderPayload,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isCheckingWallet = false);
    }
  }

  Future<void> _returnToDropDetails() async {
    if (!mounted || _dropDetailsRedirected) return;
    _dropDetailsRedirected = true;
    _dropDetailsTimer?.cancel();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Drop details missing'),
        content: const Text(
          'Please complete Drop Name, Phone Number and House No.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('OK'),
          ),
        ],
      ),
    );
    if (mounted) widget.onDropDetailsRequired?.call();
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
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _courierSummary(),
                        const SizedBox(height: 14),
                        _priceDetails(),
                        const SizedBox(height: 14),
                        _dropDetails(),
                        const SizedBox(height: 14),
                        // const SizedBox(height: 14),
                        // _notice(),
                        // const SizedBox(height: 16),
                        // const Text(
                        //   'DELIVERY INSTRUCTIONS (OPTIONAL)',
                        //   style: TextStyle(
                        //     color: Color(0xFF6B6B73),
                        //     fontSize: 12,
                        //     fontWeight: FontWeight.bold,
                        //   ),
                        // ),
                        // const SizedBox(height: 7),
                        // TextField(
                        //   controller: instructionController,
                        //   maxLines: 3,
                        //   decoration: InputDecoration(
                        //     hintText: 'e.g. Fragile, call before delivery',
                        //     filled: true,
                        //     fillColor: Colors.white,
                        //     border: OutlineInputBorder(
                        //       borderRadius: BorderRadius.circular(15),
                        //       borderSide: BorderSide.none,
                        //     ),
                        //   ),
                        // ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: _confirmButton(),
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
                'Confirm Order',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${widget.courierName} - $_displayServiceName',
            style: const TextStyle(color: Color(0xFFB7BCE0)),
          ),
        ],
      ),
    );
  }

  Widget _courierSummary() {
    return _card(
      Row(
        children: [
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFF424A),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Text(
              widget.courierCode,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.courierName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  widget.deliveryDate,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
                ),
              ],
            ),
          ),
          _badge('Cheapest', const Color(0xFFE3F7E7)),
        ],
      ),
    );
  }

  Widget _priceDetails() {
    return _card(
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.zero,
          childrenPadding: EdgeInsets.zero,
          initiallyExpanded: false,
          title: const Text(
            'Order Details',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          subtitle: Text(
            'Total: Rs ${widget.total.toStringAsFixed(2)}',
            style: const TextStyle(color: Color(0xFF172786)),
          ),
          children: [
            _row('Pickup location', _locationText(_pickup, widget.origin)),
            _row('Pickup name', _value(_pickup, 'name')),
            _row('Pickup phone', _value(_pickup, 'mobile')),
            _row('Drop location', _locationText(_drop, widget.destination)),
            _row('Drop name', _value(_drop, 'name')),
            _row('Drop phone', _value(_drop, 'mobile')),
            _row('Courier', '${widget.courierName} $_displayServiceName'),
            _row('Weight', '${widget.weightKg.toStringAsFixed(1)} kg'),
            _row('Freight', 'Rs ${_displayFreight.toStringAsFixed(2)}'),
            _row(
              'Fuel Surcharge',
              'Rs ${_displayFuelSurcharge.toStringAsFixed(2)}',
            ),
            _row('GST (18%)', 'Rs ${_displayGst.toStringAsFixed(2)}'),
            const Divider(),
            _row(
              'Total',
              'Rs ${widget.total.toStringAsFixed(2)}',
              bold: true,
              color: const Color(0xFF172786),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dropDetails() {
    return _card(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'DROP DETAILS',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 9),
          _dropField(
            controller: _dropNameController,
            hintText: 'Drop Name',
            icon: Icons.person_outline,
            textCapitalization: TextCapitalization.words,
          ),
          const SizedBox(height: 8),
          _dropField(
            controller: _dropPhoneController,
            hintText: 'Drop Phone Number',
            icon: Icons.phone_outlined,
            keyboardType: TextInputType.phone,
            maxLength: 10,
          ),
          const SizedBox(height: 8),
          _dropField(
            controller: _dropHouseController,
            hintText: 'Drop House No',
            icon: Icons.home_outlined,
            textCapitalization: TextCapitalization.words,
          ),
        ],
      ),
    );
  }

  Widget _dropField({
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    TextInputType? keyboardType,
    TextCapitalization textCapitalization = TextCapitalization.none,
    int? maxLength,
  }) {
    return TextField(
      controller: controller,
      readOnly: true,
      showCursor: false,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      maxLength: maxLength,
      decoration: InputDecoration(
        counterText: '',
        hintText: hintText,
        hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 12),
        prefixIcon: Icon(icon, size: 19, color: Colors.black87),
        filled: true,
        fillColor: const Color(0xFFF7F7F9),
        contentPadding: const EdgeInsets.symmetric(vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Color(0xFFE6E6EB)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: const BorderSide(color: Color(0xFF172786)),
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TextStyle(
                color: bold ? Colors.black : Colors.grey.shade600,
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
                fontSize: bold ? 16 : 14,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value.isEmpty ? '—' : value,
              textAlign: TextAlign.left,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color ?? Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: bold ? 20 : 14,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _notice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF0FF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        'AWB number and tracking link will be sent via SMS '
        'after pickup is scheduled.',
        style: TextStyle(color: Color(0xFF172786), fontSize: 12),
      ),
    );
  }

  Widget _card(Widget child) {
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
      child: child,
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(15),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF23822E),
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _confirmButton() {
    return Container(
      color:  const Color(0xFFF2F2F7),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // _commissionCard(),
              // const SizedBox(height: 10),
              // _documentNotice(),
              const SizedBox(height: 12),
              Row(
                children: [
                  // Expanded(
                  //   child: SizedBox(
                  //     height: 80,
                  //     child: OutlinedButton.icon(
                  //       onPressed: () {
                  //         ScaffoldMessenger.of(context).showSnackBar(
                  //           const SnackBar(
                  //             content: Text('Document checklist is ready.'),
                  //           ),
                  //         );
                  //       },
                  //       icon: const Text('📄', style: TextStyle(fontSize: 20)),
                  //       label: const Text(
                  //         'Check Docs',
                  //         style: TextStyle(
                  //           color: AppColors.primaryMain,
                  //           fontSize: 17,
                  //           fontWeight: FontWeight.w800,
                  //         ),
                  //       ),
                  //       style: OutlinedButton.styleFrom(
                  //         backgroundColor: const Color(0xFFE8F5EF),
                  //         side: BorderSide.none,
                  //         shape: RoundedRectangleBorder(
                  //           borderRadius: BorderRadius.circular(15),
                  //         ),
                  //       ),
                  //     ),
                  //   ),
                  // ),
                  // const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 60,
                      child: ElevatedButton(
                        onPressed: _isCheckingWallet ? null : _proceedToPayment,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFC400),
                          foregroundColor: Colors.black,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(15),
                          ),
                        ),
                        child: _isCheckingWallet
                            ? const SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text(
                                'Confirm Booking',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _commissionCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0B8048),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR COMMISSION',
                  style: TextStyle(
                    color: Color(0xFFB8DDC8),
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: .5,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  '₹89.00',
                  style: TextStyle(
                    color: AppColors.primaryButton,
                    fontSize: 27,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                Text(
                  '8% · Credited after delivery',
                  style: TextStyle(color: Color(0xFFB8DDC8), fontSize: 11),
                ),
              ],
            ),
          ),
          Container(
            width: 43,
            height: 43,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              color: AppColors.primaryButton,
              shape: BoxShape.circle,
            ),
            child: const Text('💰', style: TextStyle(fontSize: 23)),
          ),
        ],
      ),
    );
  }

  Widget _documentNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F5EF),
        border: Border.all(color: const Color(0xFFB5DCC7)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text(
        '📋 Ensure customer has signed the Consignment\nNote. Check required docs before rider pickup.',
        style: TextStyle(
          color: AppColors.primaryMain,
          fontSize: 12,
          height: 1.4,
        ),
      ),
    );
  }
}
