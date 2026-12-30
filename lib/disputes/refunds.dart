import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/disputes/provider/disputes_provider.dart';
import 'package:yogayog/disputes/refundsdetails.dart';

/// API `claim_type` values and the text shown for each of them.
const _ticketTypes = <String, String>{
  'wallet_payment_issues': 'Wallet Payment Issues',
  'incorrect_charges': 'Incorrect Charges',
  'order_delivery_problems': 'Order Delivery Problems',
  'account_kyc_issues': 'Account KYC Issues',
  'website_bugs': 'Website Bugs',
  'other': 'Other',
};

class Refunds extends StatefulWidget {
  const Refunds({super.key});

  @override
  State<Refunds> createState() => _RefundsState();
}

class _RefundsState extends State<Refunds> {
  static const _blue = AppColors.primaryMain;
  static const _background = Color(0xFFF5F6FA);
  int _selectedTab = 0;
  final _provider = DisputesProvider();
  List<DisputeIssue> _issues = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadIssues();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _loadIssues() async {
    // Support tickets first, then the order claims shown here before.
    final results = await Future.wait([
      _provider.getTickets(),
      _provider.getIssues(),
    ]);
    if (!mounted) return;
    final tickets = results[0];
    final ticketIds = tickets.map((ticket) => ticket.claimId).toSet();
    setState(() {
      _issues = [
        ...tickets,
        ...results[1].where((issue) => !ticketIds.contains(issue.claimId)),
      ];
      _isLoading = false;
      _errorMessage = _provider.errorMessage;
    });
    final error = _errorMessage;
    if (error != null && _issues.isNotEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error)));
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
        backgroundColor: _background,
      
        appBar: AppBar(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          elevation: 0,
          toolbarHeight: 84,
          leading: IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, size: 18),
          ),
          title: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'My Tickets',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              ),
              SizedBox(height: 3),
              Text(
                'Track every support request',
                style: TextStyle(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
        body: ListView(
          // Keeps the last card clear of the phone's navigation bar.
          padding: EdgeInsets.fromLTRB(
            6,
            14,
            6,
            20 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                 _createTicketButton(),
                _tabButton('My Tickets (${_openCount()})', 0),
                _tabButton('Resolved (${_resolvedCount()})', 1),
              ],
            ),
            const SizedBox(height: 15),
            if (_isLoading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_errorMessage != null && _issues.isEmpty)
              _emptyCard(_errorMessage!)
            else
              ...(_claimsForSelectedTab().isEmpty
                  ? <Widget>[
                      _emptyCard(
                        _selectedTab == 0
                            ? 'No open claims yet'
                            : 'No resolved claims yet',
                      ),
                    ]
                  : _claimsForSelectedTab()
                        .map(
                          (claim) => Padding(
                            padding: const EdgeInsets.only(bottom: 11),
                            child: GestureDetector(
                              onTap: claim.ticketId == null
                                  ? null
                                  : () => _openTicketDetails(claim),
                              child: _apiClaimCard(claim),
                            ),
                          ),
                        )
                        .toList()),
          ],
        ),
      ),
    );
  }

  int _openCount() => _issues.where((claim) => !_isClosed(claim)).length;

  int _resolvedCount() => _issues.where(_isClosed).length;

  bool _isClosed(DisputeIssue claim) {
    return {
      'resolved',
      'refunded',
      'closed',
    }.contains(claim.status.toLowerCase());
  }

  List<DisputeIssue> _claimsForSelectedTab() {
    return _issues.where((claim) {
      final closed = _isClosed(claim);
      return _selectedTab == 1 ? closed : !closed;
    }).toList();
  }

  Widget _emptyCard(String message) {
    return _card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            message,
            style: const TextStyle(color: Color(0xFF667085), fontSize: 12),
          ),
        ),
      ),
    );
  }

  Widget _apiClaimCard(DisputeIssue claim) {
    final closed = _isClosed(claim);
    final statusText = closed ? 'Resolved' : 'Reviewing';
    final statusBackground = closed
        ? const Color(0xFFE4F8E8)
        : const Color(0xFFFFF3C4);
    final statusForeground = closed
        ? const Color(0xFF198345)
        : const Color(0xFF8B6900);

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  '${_issueLabel(claim.claimType)} · ${claim.claimId}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _pill(statusText, statusBackground, statusForeground),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  claim.orderId.isEmpty
                      ? 'Submitted ${claim.createdAt}'
                      : 'Order ${claim.orderId} · Submitted ${claim.createdAt}',
                  style: const TextStyle(
                    color: Color(0xFF667085),
                    fontSize: 10,
                  ),
                ),
              ),
              if (claim.ticketId != null) ...[
                const SizedBox(width: 8),
                _detailsButton(claim),
              ],
            ],
          ),
          if (claim.orderId.isEmpty && claim.remarks.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(claim.remarks, style: const TextStyle(fontSize: 12)),
          ],
          if (claim.picture.isNotEmpty) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                claim.picture,
                height: 110,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _bar(_blue)),
              const SizedBox(width: 6),
              Expanded(child: _bar(closed ? _blue : const Color(0xFFFFC400))),
              const SizedBox(width: 6),
              Expanded(child: _bar(closed ? _blue : const Color(0xFFD9DDE5))),
            ],
          ),
          const SizedBox(height: 14),
          _timelineItem(Icons.check, 'Claim submitted', claim.createdAt, true),
          const SizedBox(height: 14),
          _timelineItem(
            closed ? Icons.check : Icons.circle,
            closed ? 'Claim resolved' : 'Evidence under review',
            closed ? claim.status : 'We’ll update you within 48 hours',
            closed,
          ),
        ],
      ),
    );
  }

  String _issueLabel(String code) {
    switch (code) {
      case 'item_mismatch':
        return 'Package issue';
      case 'not_received_shipment':
        return 'Delivery issue';
      case 'damaged':
        return 'Payment & refund';
      default:
        return _ticketTypes[code] ?? (code.isEmpty ? 'Claim' : code);
    }
  }

  Widget _detailsButton(DisputeIssue ticket) {
    return ElevatedButton(
      onPressed: () => _openTicketDetails(ticket),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryButton,
        foregroundColor: _blue,
        elevation: 0,
        minimumSize: const Size(0, 32),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: const Text(
        'Details',
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }

  void _openTicketDetails(DisputeIssue ticket) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RefundsDetails(
          ticketId: ticket.ticketId!,
          issueLabel: _issueLabel(ticket.claimType),
        ),
      ),
    );
  }

  Future<void> _openCreateTicket() async {
    final message = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => _CreateTicketSheet(provider: _provider),
    );
    if (message == null || !mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
    setState(() => _selectedTab = 0);
    await _loadIssues();
  }

  Widget _createTicketButton() {
    return GestureDetector(
      onTap: _openCreateTicket,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.primaryButton,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Text(
          '+ Create Ticket',
          style: TextStyle(
            color: _blue,
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _tabButton(String label, int index) {
    final selected = _selectedTab == index;
    return GestureDetector(
      onTap: () => setState(() => _selectedTab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? _blue : Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : const Color(0xFF667085),
            fontSize: 11,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _reviewingClaim() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: Text(
                  'Package issue · YCG-2025-\n00921',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              _pill(
                'Reviewing',
                const Color(0xFFFFF3C4),
                const Color(0xFF8B6900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '₹149 requested · Submitted today at 5:54 PM',
            style: TextStyle(color: Color(0xFF667085), fontSize: 10),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _bar(_blue)),
              const SizedBox(width: 6),
              Expanded(child: _bar(const Color(0xFFFFC400))),
              const SizedBox(width: 6),
              Expanded(child: _bar(const Color(0xFFD9DDE5))),
            ],
          ),
          const SizedBox(height: 14),
          _timelineItem(
            Icons.check,
            'Claim submitted',
            'Today · 5:54 PM',
            true,
          ),
          const SizedBox(height: 14),
          _timelineItem(
            Icons.circle,
            'Evidence under review',
            'We’ll update you within 48 hours',
            false,
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: Color(0xFFE5E7ED)),
          const SizedBox(height: 10),
          Row(
            children: [
              _actionText('View claim details'),
              const Spacer(),
              _actionText('Contact support'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _refundedClaim() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Refund · YCG-2025-00872',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
              _pill(
                'Refunded',
                const Color(0xFFE4F8E8),
                const Color(0xFF198345),
              ),
            ],
          ),
          const SizedBox(height: 9),
          const Text(
            '₹210 sent to UPI · Aug 3, 2025',
            style: TextStyle(color: Color(0xFF667085), fontSize: 10),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              const Text(
                'Transaction ID',
                style: TextStyle(color: Color(0xFF667085), fontSize: 10),
              ),
              const Spacer(),
              _actionText('View details'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar(Color color) => Container(
    height: 4,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(3),
    ),
  );

  Widget _timelineItem(
    IconData icon,
    String title,
    String detail,
    bool active,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 19,
          height: 19,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? _blue : const Color(0xFFFFC400),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: active ? 13 : 8,
            color: active ? Colors.white : const Color(0xFF775B00),
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 3),
            Text(
              detail,
              style: const TextStyle(color: Color(0xFF667085), fontSize: 10),
            ),
          ],
        ),
      ],
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0D000000),
            blurRadius: 9,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _pill(String text, Color background, Color foreground) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: foreground,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _actionText(String label) {
    return InkWell(
      onTap: () => ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(label))),
      child: Text(
        label,
        style: const TextStyle(
          color: _blue,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CreateTicketSheet extends StatefulWidget {
  const _CreateTicketSheet({required this.provider});

  final DisputesProvider provider;

  @override
  State<_CreateTicketSheet> createState() => _CreateTicketSheetState();
}

class _CreateTicketSheetState extends State<_CreateTicketSheet> {
  final _formKey = GlobalKey<FormState>();
  final _remarksController = TextEditingController();
  String? _claimType;
  bool _isTypeListOpen = false;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _isTypeListOpen = false;
      _errorMessage = null;
    });
    final message = await widget.provider.createTicket(
      claimType: _claimType!,
      remarks: _remarksController.text.trim(),
    );
    if (!mounted) return;
    if (message != null) {
      Navigator.of(context).pop(message);
      return;
    }
    setState(() {
      _isSubmitting = false;
      _errorMessage =
          widget.provider.errorMessage ?? 'Unable to create ticket';
    });
  }

  /// The options open inside the form, so they always appear below the field.
  Widget _issueTypeField() {
    return FormField<String>(
      validator: (value) =>
          value == null ? 'Please select an issue type' : null,
      builder: (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _isSubmitting
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() => _isTypeListOpen = !_isTypeListOpen);
                  },
            child: InputDecorator(
              isEmpty: _claimType == null,
              decoration: _decoration('Select issue type').copyWith(
                errorText: field.errorText,
                suffixIcon: Icon(
                  _isTypeListOpen
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                ),
              ),
              child: Text(
                _ticketTypes[_claimType] ?? '',
                style: const TextStyle(fontSize: 13),
              ),
            ),
          ),
          if (_isTypeListOpen)
            Container(
              margin: const EdgeInsets.only(top: 6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE1E4EC)),
              ),
              child: Column(
                children: [
                  for (final type in _ticketTypes.entries)
                    InkWell(
                      onTap: () {
                        field.didChange(type.key);
                        if (field.hasError) field.validate();
                        setState(() {
                          _claimType = type.key;
                          _isTypeListOpen = false;
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 12,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                type.value,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            if (type.key == _claimType)
                              const Icon(Icons.check, size: 18),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  InputDecoration _decoration(String hint) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
      contentPadding: const EdgeInsets.all(13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFE1E4EC)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const labelStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w700);
    final media = MediaQuery.of(context);
    return PopScope(
      canPop: !_isSubmitting,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          18,
          16,
          16 + media.viewInsets.bottom + media.padding.bottom,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Create Ticket',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 16),
              const Text('Issue type', style: labelStyle),
              const SizedBox(height: 7),
              _issueTypeField(),
              const SizedBox(height: 14),
              const Text('Remarks', style: labelStyle),
              const SizedBox(height: 7),
              TextFormField(
                controller: _remarksController,
                enabled: !_isSubmitting,
                maxLines: 3,
                style: const TextStyle(fontSize: 13),
                decoration: _decoration('Describe what happened...'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Please enter remarks'
                    : null,
              ),
              if (_errorMessage != null) ...[
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _isSubmitting ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryButton,
                  foregroundColor: AppColors.primaryMain,
                  minimumSize: const Size.fromHeight(48),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text(
                        'Submit Ticket',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
