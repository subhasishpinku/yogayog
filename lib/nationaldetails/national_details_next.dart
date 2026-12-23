import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:yogayog/constants/app_colors.dart';

class NationalDetailsNext extends StatefulWidget {
  const NationalDetailsNext({
    super.key,
    required this.selectedPackageType,
    required this.selectedPackageSize,
    required this.onPackageTypeChanged,
    required this.onPackageSizeChanged,
    required this.piecesController,
    required this.weightController,
    required this.onPiecesChanged,
    required this.packageBoxesBuilder,
    required this.packageBoxesVersion,
    required this.onReviewAndConfirm,
  });

  final String selectedPackageType;
  final String selectedPackageSize;
  final ValueChanged<String> onPackageTypeChanged;
  final ValueChanged<String> onPackageSizeChanged;
  final TextEditingController piecesController;
  final TextEditingController weightController;
  final ValueChanged<String> onPiecesChanged;
  final Widget Function() packageBoxesBuilder;
  final ValueListenable<int> packageBoxesVersion;
  final VoidCallback onReviewAndConfirm;

  @override
  State<NationalDetailsNext> createState() => _NationalDetailsNextState();
}

class _NationalDetailsNextState extends State<NationalDetailsNext> {
  static const _blue = AppColors.primaryMain;
  static const _yellow = AppColors.primaryButton;
  late String _selectedType;
  late String _selectedSize;

  @override
  void initState() {
    super.initState();
    _selectedType = widget.selectedPackageType;
    _selectedSize = widget.selectedPackageSize;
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
        backgroundColor: const Color(0xFFF4F4FA),
        appBar: AppBar(
          backgroundColor: _blue,
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'Select Package',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
          children: [
            const Text(
              'Select Your Package',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _packageType('Document', Icons.mail_outline)),
                const SizedBox(width: 14),
                Expanded(
                  child: _packageType(
                    'Non-document',
                    Icons.inventory_2_outlined,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Select Package Size',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _sizeChip('0 - 500g'),
                _sizeChip('500g - 1kg'),
                _sizeChip('Greater than 1kg'),
              ],
            ),
            const SizedBox(height: 24),
            const Text(
              'Enter Package Details',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            _inputRow(
              'Number of Total Pieces :',
              widget.piecesController,
              '1',
              onChanged: (value) {
                widget.onPiecesChanged(value);
                setState(() {});
              },
            ),
            const SizedBox(height: 12),
            _inputRow(
              'Approximate Weight (KG) :',
              widget.weightController,
              'e.g., 2.5',
            ),
            if (_selectedSize != 'Greater than 1kg')
              Padding(
                padding: const EdgeInsets.only(left: 174, top: 4),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '💡 Weight set to ${widget.weightController.text}kg for this size',
                    style: const TextStyle(
                      color: Color(0xFF536078),
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            if (_selectedType == 'Non-document') ...[
              const SizedBox(height: 16),
              ValueListenableBuilder<int>(
                valueListenable: widget.packageBoxesVersion,
                builder: (_, __, ___) => widget.packageBoxesBuilder(),
              ),
            ],
            const SizedBox(height: 30),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(16, 0, 16, 60),
          child: SizedBox(
            height: 57,
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.onReviewAndConfirm,
              style: ElevatedButton.styleFrom(
                backgroundColor: _yellow,
                foregroundColor: _blue,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Review & Confirm →',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _packageType(String title, IconData icon) {
    final selected = _selectedType == title;
    return InkWell(
      onTap: () {
        setState(() => _selectedType = title);
        widget.onPackageTypeChanged(title);
        if (title == 'Non-document') {
          if (widget.piecesController.text.trim().isEmpty) {
            widget.piecesController.text = '1';
          }
          widget.onPiecesChanged(widget.piecesController.text.trim());
        }
      },
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 68,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEFF8FF) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFF00A6A6) : Colors.transparent,
            width: 2,
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 5,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: selected ? const Color(0xFF008C8C) : Colors.brown,
              size: 25,
            ),
            const SizedBox(height: 3),
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sizeChip(String size) {
    final selected = _selectedSize == size;
    return InkWell(
      onTap: () {
        setState(() => _selectedSize = size);
        widget.onPackageSizeChanged(size);
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF2FFFF) : const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: selected ? const Color(0xFF009B9B) : const Color(0xFFD0D0D0),
          ),
        ),
        child: Text(
          size,
          style: TextStyle(
            color: selected ? const Color(0xFF008C8C) : Colors.black,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _inputRow(
    String label,
    TextEditingController controller,
    String hint, {
    ValueChanged<String>? onChanged,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 170,
          child: Padding(
            padding: const EdgeInsets.only(top: 15),
            child: Text(
              label,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            onChanged: onChanged,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: hint,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
