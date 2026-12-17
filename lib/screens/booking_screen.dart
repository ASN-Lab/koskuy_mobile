import 'package:flutter/material.dart';
import 'package:koskuy_mobile/core/api_exception.dart';
import 'package:koskuy_mobile/repositories/koskuy_repository.dart';
import 'package:koskuy_mobile/theme/app_theme.dart';

class BookingScreen extends StatefulWidget {
  final int kosId;
  final String? kosTitle;
  final String? kosLocation;
  final String? kosPrice;

  const BookingScreen({
    super.key,
    required this.kosId,
    this.kosTitle,
    this.kosLocation,
    this.kosPrice,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _dateController = TextEditingController();
  final _notesController = TextEditingController();
  final _repo = KosKuyRepository();

  bool _isLoading = false;
  Map<String, String> _fieldErrors = {};

  final List<String> _quickNotes = const [
    'Rencana mulai menempati kamar di tanggal ini',
    'Ingin survei kamar terlebih dahulu',
    'Membawa barang elektronik tambahan',
  ];

  Future<void> _selectDate() async {
    if (_isLoading) return;

    final now = DateTime.now();

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: 'Pilih Tanggal Booking',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: KosKuyColors.brand600,
              onPrimary: Colors.white,
              onSurface: Color(0xFF101828),
            ),
          ),
          child: child!,
        );
      },
    );

    if (selectedDate != null && mounted) {
      setState(() {
        _fieldErrors.remove('booking_date');
        _dateController.text =
            '${selectedDate.year}-'
            '${selectedDate.month.toString().padLeft(2, '0')}-'
            '${selectedDate.day.toString().padLeft(2, '0')}';
      });
    }
  }

  Future<void> _submitBooking() async {
    FocusScope.of(context).unfocus();

    setState(() {
      _fieldErrors = {};
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    final notesText = _notesController.text.trim();
    final draft = BookingDraft(
      kosId: widget.kosId,
      kosTitle: widget.kosTitle ?? 'Kos #${widget.kosId}',
      bookingDate: _dateController.text,
      notes: notesText.isEmpty ? null : notesText,
    );

    try {
      final outcome = await _repo.submitBooking(draft);

      if (!mounted) return;

      final (String message, Color bgColor, IconData icon) = switch (outcome) {
        SubmitOutcome.created => (
            'Booking berhasil dikirim. Menunggu konfirmasi pemilik kos.',
            const Color(0xFF16A34A),
            Icons.check_circle_rounded,
          ),
        SubmitOutcome.alreadyRecorded => (
            'Pengajuan booking sudah tercatat sebelumnya.',
            const Color(0xFF16A34A),
            Icons.check_circle_rounded,
          ),
        SubmitOutcome.queued => (
            'Sedang offline: pengajuan disimpan ke antrean dan akan disinkronkan saat online.',
            Colors.orange.shade800,
            Icons.cloud_off_rounded,
          ),
      };

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(message)),
            ],
          ),
          backgroundColor: bgColor,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );

      Navigator.pop(context, true);
    } on ValidationException catch (e) {
      if (!mounted) return;

      setState(() {
        _fieldErrors = e.errors.map(
          (key, values) => MapEntry(key, values.first),
        );
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(e.message)),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(e.message)),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      final errorMessage = e.toString().replaceFirst('Exception: ', '');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.error_outline_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(child: Text(errorMessage)),
            ],
          ),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  InputDecoration _inputDecoration({
    required String hint,
    Widget? prefixIcon,
    Widget? suffixIcon,
    String? errorText,
  }) {
    return InputDecoration(
      hintText: hint,
      errorText: errorText,
      hintStyle: const TextStyle(
        color: KosKuyColors.ink400,
        fontSize: 14,
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KosKuyColors.ink100),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: KosKuyColors.ink100),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(
          color: KosKuyColors.brand600,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red),
      ),
    );
  }

  Widget _buildSectionTitle(String title, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF101828),
            ),
          ),
          if (required) ...[
            const SizedBox(width: 4),
            const Text(
              '*',
              style: TextStyle(
                color: Colors.red,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildKosSummaryCard() {
    if (widget.kosTitle == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: KosKuyColors.ink100),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: KosKuyColors.brand600.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.home_work_rounded,
              color: KosKuyColors.brand600,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.kosTitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF101828),
                  ),
                ),
                if (widget.kosLocation != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    widget.kosLocation!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: KosKuyColors.ink400,
                    ),
                  ),
                ],
                if (widget.kosPrice != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    widget.kosPrice!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: KosKuyColors.brand600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInformation() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: KosKuyColors.brand600.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: KosKuyColors.brand600.withValues(alpha: 0.25),
        ),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: KosKuyColors.brand600,
            size: 20,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Pastikan tanggal booking sesuai rencana kedatangan. '
              'Permintaan booking akan diteruskan ke pemilik kos untuk dikonfirmasi sebelum pembayaran dilakukan.',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Color(0xFF101828),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _dateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text(
          'Booking Kos',
          style: TextStyle(
            color: Color(0xFF101828),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF101828),
        elevation: 0,
        surfaceTintColor: Colors.white,
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: KosKuyColors.brand600,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Ajukan Booking Kos',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Lengkapi formulir berikut untuk mengajukan permintaan booking kamar kos.',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                _buildKosSummaryCard(),
                _buildSectionTitle(
                  'Tanggal Masuk / Booking',
                  required: true,
                ),
                TextFormField(
                  controller: _dateController,
                  readOnly: true,
                  onTap: _isLoading ? null : _selectDate,
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Tanggal booking wajib dipilih';
                    }
                    return null;
                  },
                  decoration: _inputDecoration(
                    hint: 'Pilih tanggal booking (YYYY-MM-DD)',
                    errorText: _fieldErrors['booking_date'],
                    prefixIcon: const Icon(
                      Icons.calendar_today_rounded,
                      color: KosKuyColors.brand600,
                      size: 20,
                    ),
                    suffixIcon: const Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: KosKuyColors.ink400,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                _buildSectionTitle('Catatan Tambahan'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _quickNotes.map((note) {
                    return ActionChip(
                      label: Text(
                        note,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF101828),
                        ),
                      ),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: KosKuyColors.ink100),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _fieldErrors.remove('notes');
                                _notesController.text = note;
                              });
                            },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _notesController,
                  enabled: !_isLoading,
                  maxLines: 4,
                  maxLength: 500,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) {
                    if (_fieldErrors.containsKey('notes')) {
                      setState(() => _fieldErrors.remove('notes'));
                    }
                  },
                  decoration: _inputDecoration(
                    hint: 'Masukkan catatan untuk pemilik kos jika ada...',
                    errorText: _fieldErrors['notes'],
                    prefixIcon: const Padding(
                      padding: EdgeInsets.only(bottom: 65),
                      child: Icon(
                        Icons.notes_rounded,
                        color: KosKuyColors.ink400,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _buildInformation(),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _submitBooking,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: KosKuyColors.brand600,
                      disabledBackgroundColor: const Color(0xFF9CA3AF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isLoading
                        ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 19,
                                height: 19,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              ),
                              SizedBox(width: 12),
                              Text(
                                'Mengirim Booking...',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ],
                          )
                        : const Text(
                            'Ajukan Booking Sekarang',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}