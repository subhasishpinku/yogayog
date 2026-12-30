import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yogayog/constants/app_colors.dart';
import 'package:yogayog/disputes/provider/disputes_provider.dart';

class RefundsDetails extends StatefulWidget {
  const RefundsDetails({
    super.key,
    required this.ticketId,
    required this.issueLabel,
  });

  final int ticketId;
  final String issueLabel;

  @override
  State<RefundsDetails> createState() => _RefundsDetailsState();
}

class _RefundsDetailsState extends State<RefundsDetails> {
  static const _black = AppColors.primaryMain;
  static const _grey = Color(0xFF667085);

  final _provider = DisputesProvider();
  DisputeIssue? _ticket;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadDetails();
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  Future<void> _loadDetails() async {
    final ticket = await _provider.getTicketDetails(widget.ticketId);
    if (!mounted) return;
    setState(() {
      _ticket = ticket;
      _isLoading = false;
    });
  }

  void _retry() {
    setState(() => _isLoading = true);
    _loadDetails();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: _black,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppBar(
          backgroundColor: _black,
          foregroundColor: Colors.white,
          elevation: 0,
          toolbarHeight: 84,
          leading: IconButton(
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(Icons.arrow_back, size: 18),
          ),
          title: const Text(
            'Ticket Details',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
          ),
        ),
        body: _body(),
      ),
    );
  }

  Widget _body() {
    if (_isLoading) return const Center(child: CircularProgressIndicator());

    final ticket = _ticket;
    if (ticket == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _provider.errorMessage ?? 'Unable to load ticket details',
                textAlign: TextAlign.center,
                style: const TextStyle(color: _grey, fontSize: 13),
              ),
              TextButton(onPressed: _retry, child: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(
        12,
        14,
        12,
        20 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        _card([
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.issueLabel,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _statusPill(ticket.status),
            ],
          ),
          const SizedBox(height: 16),
          _row('Ticket ID', '${ticket.ticketId ?? widget.ticketId}'),
          _row('Claim ID', ticket.claimId),
          _row('Submitted', ticket.createdAt),
          _row('Last updated', ticket.updatedAt),
        ]),
        const SizedBox(height: 12),
        _card([
          _heading('Remarks'),
          Text(
            ticket.remarks.isEmpty ? '-' : ticket.remarks,
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ]),
        if (ticket.picture.isNotEmpty) ...[
          const SizedBox(height: 12),
          _card([
            _heading('Picture'),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                ticket.picture,
                width: double.infinity,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Text(
                  'Unable to load picture',
                  style: TextStyle(color: _grey, fontSize: 12),
                ),
              ),
            ),
          ]),
        ],
      ],
    );
  }

  Widget _card(List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _heading(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 95,
            child: Text(
              label,
              style: const TextStyle(color: _grey, fontSize: 12),
            ),
          ),
          Expanded(
            child: Text(
              value.isEmpty ? '-' : value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  /// Same status wording and colours as the ticket list.
  Widget _statusPill(String status) {
    final closed = const {
      'resolved',
      'refunded',
      'closed',
    }.contains(status.toLowerCase());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: closed ? const Color(0xFFE4F8E8) : const Color(0xFFFFF3C4),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        closed ? 'Resolved' : 'Reviewing',
        style: TextStyle(
          color: closed ? const Color(0xFF198345) : const Color(0xFF8B6900),
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
