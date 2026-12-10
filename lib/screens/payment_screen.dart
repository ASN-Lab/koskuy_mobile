import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import '../services/payment_service.dart';

class PaymentScreen extends StatefulWidget {
  final String type; // 'booking' or 'thrift'
  final int id;
  final String title;

  const PaymentScreen({
    super.key,
    required this.type,
    required this.id,
    required this.title,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const Color _ink950 = Color(0xFF0C1019);
  static const Color _ink900 = Color(0xFF171C2B);
  static const Color _ink700 = Color(0xFF3B4358);
  static const Color _ink600 = Color(0xFF515A72);
  static const Color _ink500 = Color(0xFF6F7891);
  static const Color _ink400 = Color(0xFF9AA2B5);
  static const Color _ink200 = Color(0xFFE0E3EA);
  static const Color _ink100 = Color(0xFFEEF0F4);
  static const Color _ink50 = Color(0xFFF7F8FA);

  static const Color _brand50 = Color(0xFFEEF2FF);
  static const Color _brand600 = Color(0xFF4F46E5);
  static const Color _brand700 = Color(0xFF4338CA);

  static const Color _accent50 = Color(0xFFECFDF5);
  static const Color _accent100 = Color(0xFFD1FAE5);
  static const Color _accent500 = Color(0xFF10B981);
  static const Color _accent600 = Color(0xFF059669);
  static const Color _accent700 = Color(0xFF047857);
  static const Color _accent800 = Color(0xFF065F46);

  Map<String, dynamic>? _paymentResponse;
  bool _isLoading = true;
  bool _isSubmitting = false;
  bool _hasActiveTransaction = false;
  String _selectedMethod = 'transfer_bank';

  XFile? _pickedFile;
  Uint8List? _proofBytes;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _loadPaymentStatus();
  }

  String _cleanError(Object error) {
    return error
        .toString()
        .replaceFirst(RegExp(r'^Exception:\s*'), '')
        .trim();
  }

  bool _shouldSuppressError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('transaksi tidak ditemukan') ||
        lower.contains('404');
  }

  void _showSnack(
    String message, {
    bool isError = false,
    IconData? icon,
  }) {
    if (!mounted) return;
    if (isError && _shouldSuppressError(message)) return;

    final bgColor = isError ? const Color(0xFFDC2626) : _accent700;
    final leadingIcon = icon ??
        (isError
            ? Icons.error_outline_rounded
            : Icons.check_circle_rounded);

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(leadingIcon, color: Colors.white, size: 19),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 18),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        backgroundColor: bgColor,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  void _popBack() {
    if (!mounted) return;
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop(_hasActiveTransaction);
    }
  }

  Map<String, dynamic>? _normalizeResponse(dynamic raw) {
    if (raw is! Map) return null;
    return Map<String, dynamic>.from(raw);
  }

  Map<String, dynamic>? _extractPaymentRecord(Map<String, dynamic>? resp) {
    if (resp == null) return null;

    final candidate = resp['data'] ?? resp['payment'];
    if (candidate is Map) {
      final map = Map<String, dynamic>.from(candidate);
      if (map['data'] is Map) {
        return Map<String, dynamic>.from(map['data'] as Map);
      }
      if (map.isNotEmpty) return map;
    }

    if (resp.containsKey('status') ||
        resp.containsKey('method') ||
        resp.containsKey('amount') ||
        resp.containsKey('total_transfer')) {
      return resp;
    }

    return null;
  }

  Map<String, dynamic>? _extractBankInfo(Map<String, dynamic>? resp) {
    if (resp == null) return null;
    final rawBank = resp['owner_bank'] ??
        resp['bank'] ??
        (resp['data'] is Map ? (resp['data'] as Map)['owner_bank'] : null);
    if (rawBank is Map) {
      return Map<String, dynamic>.from(rawBank);
    }
    return null;
  }

  num _parseNum(dynamic value, {num fallback = 0}) {
    if (value == null) return fallback;
    if (value is num) return value;
    final cleaned = value.toString().replaceAll(RegExp(r'[^0-9.-]'), '');
    if (cleaned.isEmpty) return fallback;
    return num.tryParse(cleaned) ?? fallback;
  }

  String _formatRupiah(dynamic value) {
    final amount = _parseNum(value, fallback: 0);
    final rounded = amount.round();
    return 'Rp ${NumberFormat.decimalPattern('id').format(rounded)}';
  }

  Future<void> _loadPaymentStatus() async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final res = await PaymentService.getPaymentStatus(widget.type, widget.id);
      if (!mounted) return;
      final normalized = _normalizeResponse(res);
      final record = _extractPaymentRecord(normalized);
      setState(() {
        _paymentResponse = normalized;
        if (record != null) {
          _hasActiveTransaction = true;
        }
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      final msg = _cleanError(e);
      if (msg.isNotEmpty && !_shouldSuppressError(msg)) {
        _showSnack(msg, isError: true);
      }
    }
  }

  Future<void> _initiatePayment() async {
    if (_isSubmitting || !mounted) return;
    setState(() {
      _isLoading = true;
      _isSubmitting = true;
    });
    try {
      if (widget.type == 'thrift') {
        await ApiService.buyThrift(widget.id);
        if (!mounted) return;
        _hasActiveTransaction = true;
      }

      final res = await PaymentService.initiatePayment(
        widget.type,
        widget.id,
        _selectedMethod,
      );
      if (!mounted) return;
      setState(() {
        _paymentResponse = _normalizeResponse(res);
        _hasActiveTransaction = true;
        _isLoading = false;
        _isSubmitting = false;
      });
      _showSnack(
        'Pesanan dikonfirmasi dan tercatat di Riwayat.',
        icon: Icons.verified_rounded,
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isSubmitting = false;
      });
      final msg = _cleanError(e);
      if (msg.isNotEmpty && !_shouldSuppressError(msg)) {
        _showSnack(msg, isError: true);
      }
    }
  }

  Future<void> _pickImage() async {
    if (!mounted) return;
    try {
      final picked = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() {
        _pickedFile = picked;
        _proofBytes = bytes;
      });
    } catch (e) {
      if (!mounted) return;
      final msg = _cleanError(e);
      _showSnack(
        msg.isNotEmpty ? msg : 'Gagal memilih foto bukti transfer.',
        isError: true,
      );
    }
  }

  Future<void> _uploadProof() async {
    if (_pickedFile == null || _isSubmitting || !mounted) return;
    setState(() {
      _isLoading = true;
      _isSubmitting = true;
    });
    try {
      await PaymentService.uploadProof(
        widget.type,
        widget.id,
        _pickedFile!,
      );
      if (!mounted) return;
      setState(() {
        _pickedFile = null;
        _proofBytes = null;
        _hasActiveTransaction = true;
        _isSubmitting = false;
      });
      _showSnack(
        'Bukti transfer terkirim. Menunggu verifikasi admin.',
        icon: Icons.mark_email_read_rounded,
      );
      await _loadPaymentStatus();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isSubmitting = false;
      });
      final msg = _cleanError(e);
      _showSnack(
        msg.isNotEmpty ? msg : 'Gagal mengunggah bukti transfer.',
        isError: true,
      );
    }
  }

  PreferredSizeWidget _buildTopBar() {
    final isBooking = widget.type == 'booking';
    final badgeLabel = isBooking ? 'KOS' : 'THRIFT';

    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      titleSpacing: 6,
      leadingWidth: 56,
      leading: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 14),
          child: InkWell(
            onTap: _popBack,
            borderRadius: BorderRadius.circular(999),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: _ink50,
                shape: BoxShape.circle,
                border: Border.all(color: _ink200),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: _ink950,
                size: 19,
              ),
            ),
          ),
        ),
      ),
      title: const Text(
        'Pembayaran',
        style: TextStyle(
          color: _ink950,
          fontSize: 18,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 18),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
            decoration: BoxDecoration(
              color: isBooking ? _brand50 : _accent50,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: isBooking
                    ? _brand600.withValues(alpha: 0.22)
                    : _accent500.withValues(alpha: 0.30),
              ),
            ),
            child: Text(
              badgeLabel,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: isBooking ? _brand700 : _accent700,
              ),
            ),
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _ink100),
      ),
    );
  }

  Widget _buildActiveOrderBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            _accent50,
            Colors.white,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _accent100),
        boxShadow: [
          BoxShadow(
            color: _accent600.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _accent100,
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              size: 18,
              color: _accent700,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Notifikasi Pesanan Aktif',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: _accent800,
                    letterSpacing: -0.1,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Pesanan tercatat di Riwayat. Kamu bisa kembali dan melanjutkannya kapan saja dari menu Riwayat.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.45,
                    color: _ink600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final paymentRecord = _extractPaymentRecord(_paymentResponse);

    return Scaffold(
      backgroundColor: _ink50,
      appBar: _buildTopBar(),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _accent600),
            )
          : RefreshIndicator(
              color: _accent600,
              backgroundColor: Colors.white,
              onRefresh: _loadPaymentStatus,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_hasActiveTransaction) ...[
                      _buildActiveOrderBanner(),
                      const SizedBox(height: 14),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: _ink100),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF101828)
                                .withValues(alpha: 0.05),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: paymentRecord == null
                          ? _buildMethodSelection()
                          : _buildPaymentDetail(paymentRecord),
                    ),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildMethodSelection() {
    final isBooking = widget.type == 'booking';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: _ink900,
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Pilih metode pembayaran',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: _ink700,
          ),
        ),
        const SizedBox(height: 12),
        _radioMethodTile(
          value: 'transfer_bank',
          title: 'Transfer Bank',
          subtitle: isBooking
              ? 'Transfer ke rekening pemilik kos'
              : 'Transfer ke rekening penjual',
          icon: Icons.account_balance_rounded,
        ),
        const SizedBox(height: 12),
        _radioMethodTile(
          value: 'cash_on_pickup',
          title: 'COD (Bayar di Tempat)',
          subtitle: isBooking
              ? 'Bayar tunai saat konfirmasi / survei'
              : 'Bayar tunai saat pengambilan barang',
          icon: Icons.payments_outlined,
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : _initiatePayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: _brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: _isSubmitting
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text(
                    'Konfirmasi Pesanan',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _radioMethodTile({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final isSelected = _selectedMethod == value;
    return InkWell(
      onTap: () => setState(() => _selectedMethod = value),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? _accent50.withValues(alpha: 0.45) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? _accent500 : _ink200,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_off_rounded,
              color: isSelected ? _accent600 : _ink400,
              size: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _ink900,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: _ink500,
                    ),
                  ),
                ],
              ),
            ),
            Icon(icon, color: isSelected ? _accent600 : _ink400, size: 22),
          ],
        ),
      ),
    );
  }

  Widget _buildPaymentDetail(Map<String, dynamic> payment) {
    final ownerBank = _extractBankInfo(_paymentResponse);
    final totalRaw = _paymentResponse?['total_transfer'] ??
        payment['total_transfer'] ??
        payment['amount'] ??
        0;
    final method = payment['method']?.toString().toLowerCase() ?? '';
    final status = payment['status']?.toString().toLowerCase() ?? 'pending';
    final uniqueCode = _parseNum(payment['unique_code'], fallback: 0);
    final proofPath = payment['proof_path'];

    final isTransfer = method == 'transfer_bank' || method == 'transfer';
    final hasProof = proofPath != null && proofPath.toString().trim().isNotEmpty;

    final bankName = ownerBank?['bank_name']?.toString().trim() ?? '';
    final bankNumber = ownerBank?['bank_number']?.toString().trim() ?? '';
    final bankHolder = ownerBank?['bank_holder']?.toString().trim() ?? '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _ink900,
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: _ink50,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _ink100),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Metode',
                    style: TextStyle(fontSize: 13, color: _ink500),
                  ),
                  Text(
                    isTransfer ? 'Transfer Bank' : 'COD (Bayar di Tempat)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _ink900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Status',
                    style: TextStyle(fontSize: 13, color: _ink500),
                  ),
                  Text(
                    _statusLabel(status),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: status == 'paid' ? _accent700 : _ink900,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        if (isTransfer) ...[
          const Text(
            'Transfer ke rekening tujuan:',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _ink900,
            ),
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _ink200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  bankName.isNotEmpty ? bankName : 'Belum diatur',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: _ink900,
                  ),
                ),
                if (bankNumber.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    bankNumber,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: _ink700,
                    ),
                  ),
                ],
                const SizedBox(height: 2),
                Text(
                  'a.n. ${bankHolder.isNotEmpty ? bankHolder : '-'}',
                  style: const TextStyle(fontSize: 13, color: _ink500),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Divider(height: 1, color: _ink100),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Nominal',
                      style: TextStyle(fontSize: 14, color: _ink700),
                    ),
                    Text(
                      _formatRupiah(totalRaw),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _accent700,
                      ),
                    ),
                  ],
                ),
                if (uniqueCode > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Termasuk kode unik ${uniqueCode.round()} untuk verifikasi.',
                    style: const TextStyle(fontSize: 12, color: _ink400),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (status == 'paid')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _accent50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Pembayaran telah dikonfirmasi dan berstatus Lunas.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _accent700,
                ),
              ),
            )
          else if (hasProof || status == 'pending_verification')
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _accent50,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Text(
                'Bukti terkirim, menunggu verifikasi admin.',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: _accent700,
                ),
              ),
            )
          else ...[
            const Text(
              'Upload bukti transfer',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _ink900,
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: _pickImage,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                height: 170,
                decoration: BoxDecoration(
                  color: _ink50,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _ink200),
                ),
                clipBehavior: Clip.antiAlias,
                child: _proofBytes != null
                    ? Image.memory(_proofBytes!, fit: BoxFit.cover)
                    : const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.cloud_upload_outlined,
                            size: 36,
                            color: _ink400,
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Pilih foto bukti transfer',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: _ink600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: (_proofBytes == null || _isSubmitting)
                    ? null
                    : _uploadProof,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _brand600,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Kirim Bukti',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ] else ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _accent50,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _accent100),
            ),
            child: const Text(
              'Bayar tunai saat transaksi/pengambilan. Hubungi pihak terkait untuk menyepakati waktu dan tempat.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: _accent800,
              ),
            ),
          ),
        ],
      ],
    );
  }

  String _statusLabel(String status) {
    switch (status) {
      case 'pending':
        return 'Menunggu Pembayaran';
      case 'pending_pickup':
        return 'Menunggu Pengambilan (COD)';
      case 'pending_verification':
        return 'Menunggu Verifikasi';
      case 'paid':
        return 'Lunas';
      default:
        return status;
    }
  }
}