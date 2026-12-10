import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';

class KosMonitoringScreen extends StatefulWidget {
  final int kosId;
  final String kosTitle;

  const KosMonitoringScreen({
    super.key,
    required this.kosId,
    required this.kosTitle,
  });

  @override
  State<KosMonitoringScreen> createState() => _KosMonitoringScreenState();
}

class _KosMonitoringScreenState extends State<KosMonitoringScreen> {
  static const Color _rose50 = Color(0xFFFFF1F2);
  static const Color _rose200 = Color(0xFFFECDD3);
  static const Color _rose700 = Color(0xFFBE123C);

  bool _isLoading = true;
  String? _error;
  List _rooms = [];
  String _filterStatus = 'all'; // 'all' | 'vacant' | 'occupied'
  bool _hasChanged = false;

  @override
  void initState() {
    super.initState();
    _loadMonitoring();
  }

  bool _isRoomOccupied(dynamic room) {
    if (room is! Map) return false;
    final val = room['is_occupied'];
    return val == true || val == 1 || val?.toString() == '1';
  }

  bool _isKosMissingError(String message) {
    final lower = message.toLowerCase();
    return lower.contains('404') ||
        lower.contains('not found') ||
        lower.contains('tidak ditemukan') ||
        lower.contains('no query results');
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        backgroundColor:
            isError ? const Color(0xFFDC2626) : KosKuyColors.ink900,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  dynamic _extractRooms(Map data) {
    if (data['rooms'] is List) return data['rooms'];
    if (data['kos_rooms'] is List) return data['kos_rooms'];
    if (data['kos'] is Map && (data['kos'] as Map)['rooms'] is List) {
      return (data['kos'] as Map)['rooms'];
    }
    if (data['data'] is Map && (data['data'] as Map)['rooms'] is List) {
      return (data['data'] as Map)['rooms'];
    }
    if (data['data'] is Map && (data['data'] as Map)['kos_rooms'] is List) {
      return (data['data'] as Map)['kos_rooms'];
    }
    return const [];
  }

  Future<void> _loadMonitoring() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await ApiService.getKosMonitoring(widget.kosId);
      final rawRooms = _extractRooms(data);

      if (!mounted) return;
      setState(() {
        _rooms = rawRooms is List ? List.from(rawRooms) : [];
        _isLoading = false;
      });
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      if (!mounted) return;

      if (_isKosMissingError(msg)) {
        setState(() {
          _rooms = [];
          _hasChanged = true;
          _isLoading = false;
        });
        if (Navigator.canPop(context)) {
          Navigator.pop(context, true);
        }
        return;
      }

      setState(() {
        _error = msg;
        _isLoading = false;
      });
    }
  }

  Future<void> _showRoomDialog({Map? room}) async {
    final bool isEdit = room != null;
    final int? editRoomId =
        isEdit ? int.tryParse(room['id']?.toString() ?? '') : null;
    if (isEdit && editRoomId == null) return;

    final roomController = TextEditingController(
      text: room?['room_name']?.toString() ?? '',
    );
    final tenantController = TextEditingController(
      text: room?['tenant_name']?.toString() ?? '',
    );
    bool isOccupied = isEdit ? _isRoomOccupied(room) : false;
    String? dialogError;
    bool isSaving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          title: Text(
            isEdit ? 'Edit Status Kamar' : 'Tambah Kamar Baru',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
              letterSpacing: -0.3,
            ),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: roomController,
                  decoration: const InputDecoration(
                    labelText: 'Nama / Nomor Kamar',
                    hintText: 'Contoh: Kamar A1',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tenantController,
                  decoration: const InputDecoration(
                    labelText: 'Nama Penghuni (opsional)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  activeThumbColor: KosKuyColors.brand600,
                  title: const Text(
                    'Status Terisi',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: KosKuyColors.ink800,
                    ),
                  ),
                  subtitle: Text(
                    isOccupied
                        ? 'Kamar sedang dihuni penyewa'
                        : 'Kamar kosong dan siap disewakan',
                    style: const TextStyle(
                      fontSize: 12,
                      color: KosKuyColors.ink500,
                    ),
                  ),
                  value: isOccupied,
                  onChanged: (val) {
                    setDialogState(() {
                      isOccupied = val;
                      if (!val) tenantController.clear();
                    });
                  },
                ),
                if (dialogError != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    dialogError!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: _rose700,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
          actions: [
            TextButton(
              onPressed: isSaving ? null : () => Navigator.pop(ctx, false),
              child: const Text(
                'Batal',
                style: TextStyle(
                  color: KosKuyColors.ink600,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      final roomName = roomController.text.trim();
                      if (roomName.isEmpty) {
                        setDialogState(
                          () => dialogError = 'Nama kamar wajib diisi.',
                        );
                        return;
                      }

                      final tenantName =
                          isOccupied ? tenantController.text.trim() : '';

                      setDialogState(() {
                        dialogError = null;
                        isSaving = true;
                      });

                      try {
                        if (isEdit) {
                          await ApiService.updateKosRoom(
                            kosId: widget.kosId,
                            roomId: editRoomId!,
                            roomName: roomName,
                            tenantName: tenantName,
                            isOccupied: isOccupied,
                          );
                        } else {
                          await ApiService.createKosRoom(
                            kosId: widget.kosId,
                            roomName: roomName,
                            tenantName: tenantName,
                            isOccupied: isOccupied,
                          );
                        }
                        if (ctx.mounted) Navigator.pop(ctx, true);
                      } catch (e) {
                        if (ctx.mounted) {
                          setDialogState(() {
                            dialogError = e
                                .toString()
                                .replaceFirst('Exception: ', '');
                            isSaving = false;
                          });
                        }
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: KosKuyColors.brand600,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: const StadiumBorder(),
              ),
              child: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Simpan',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
            ),
          ],
        ),
      ),
    );

    roomController.dispose();
    tenantController.dispose();

    if (saved == true) {
      _hasChanged = true;
      _showSnack(isEdit ? 'Data kamar diperbarui' : 'Kamar baru ditambahkan');
      await _loadMonitoring();
    }
  }

  Future<void> _deleteRoom(int roomId, String roomName) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Hapus Kamar?',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: KosKuyColors.ink900,
          ),
        ),
        content: Text(
          'Hapus "$roomName" dari daftar kamar?',
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: KosKuyColors.ink600,
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(
                color: KosKuyColors.ink600,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: _rose700,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    try {
      await ApiService.deleteKosRoom(kosId: widget.kosId, roomId: roomId);
      _hasChanged = true;
      if (mounted) {
        setState(() {
          _rooms.removeWhere(
            (item) =>
                item is Map && int.tryParse(item['id'].toString()) == roomId,
          );
        });
      }
      _showSnack('Kamar "$roomName" dihapus');
      await _loadMonitoring();
    } catch (e) {
      _showSnack(
        e.toString().replaceFirst('Exception: ', ''),
        isError: true,
      );
    }
  }

  List get _filteredRooms {
    if (_filterStatus == 'occupied') {
      return _rooms.where(_isRoomOccupied).toList();
    }
    if (_filterStatus == 'vacant') {
      return _rooms.where((r) => !_isRoomOccupied(r)).toList();
    }
    return _rooms;
  }

  void _handleBack() {
    Navigator.pop(context, _hasChanged);
  }

  @override
  Widget build(BuildContext context) {
    final totalCount = _rooms.length;
    final occupiedCount = _rooms.where(_isRoomOccupied).length;
    final vacantCount = totalCount - occupiedCount;
    final visibleRooms = _filteredRooms;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: KosKuyColors.ink50,
        body: RefreshIndicator(
          color: KosKuyColors.brand600,
          backgroundColor: Colors.white,
          onRefresh: _loadMonitoring,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildDarkHeader(
                  totalCount: totalCount,
                  occupiedCount: occupiedCount,
                  vacantCount: vacantCount,
                ),
                Transform.translate(
                  offset: const Offset(0, -28),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                    child: _isLoading
                        ? _buildLoadingCard()
                        : _error != null
                            ? _buildErrorCard(_error!)
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildFilterCard(visibleRooms.length),
                                  const SizedBox(height: 14),
                                  if (visibleRooms.isEmpty)
                                    _buildEmptyCard(
                                      totalCount == 0
                                          ? 'Belum ada data kamar terdaftar untuk unit ini.'
                                          : 'Tidak ada kamar pada filter ini.',
                                    )
                                  else
                                    for (int i = 0;
                                        i < visibleRooms.length;
                                        i++) ...[
                                      if (i > 0) const SizedBox(height: 12),
                                      _buildRoomCard(visibleRooms[i]),
                                    ],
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

  Widget _buildDarkHeader({
    required int totalCount,
    required int occupiedCount,
    required int vacantCount,
  }) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: Color(0xFF0C1019),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0C1019),
            Color(0xFF141B2D),
            Color(0xFF171E36),
          ],
        ),
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(32),
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -50,
            right: -40,
            child: Container(
              width: 210,
              height: 210,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    KosKuyColors.brand500.withValues(alpha: 0.24),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 52),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      InkWell(
                        onTap: _handleBack,
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.08),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () => _showRoomDialog(),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text(
                          'Tambah Kamar',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: KosKuyColors.brand600,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          shape: const StadiumBorder(),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Monitoring Kamar',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.8,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Pantau okupansi dan status ketersediaan tiap kamar unit.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Color(0xFF9AA2B5),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: _headerStatTile(
                          label: 'Total Kamar',
                          value: '$totalCount',
                          accent: const Color(0xFF818CF8),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _headerStatTile(
                          label: 'Terisi',
                          value: '$occupiedCount',
                          accent: const Color(0xFFFBBF24),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _headerStatTile(
                          label: 'Kosong',
                          value: '$vacantCount',
                          accent: const Color(0xFF34D399),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _headerStatTile({
    required String label,
    required String value,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterCard(int visibleCount) {
    final options = [
      (key: 'all', label: 'Semua'),
      (key: 'vacant', label: 'Kosong'),
      (key: 'occupied', label: 'Terisi'),
    ];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: options.map((opt) {
                  final active = _filterStatus == opt.key;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => setState(() => _filterStatus = opt.key),
                      borderRadius: BorderRadius.circular(999),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: active
                              ? KosKuyColors.ink900
                              : KosKuyColors.ink50,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active
                                ? KosKuyColors.ink900
                                : KosKuyColors.ink200,
                          ),
                        ),
                        child: Text(
                          opt.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: active ? Colors.white : KosKuyColors.ink700,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          Text(
            '$visibleCount unit',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: KosKuyColors.ink500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoomCard(dynamic rawRoom) {
    final room = rawRoom is Map ? rawRoom : <dynamic, dynamic>{};
    final occupied = _isRoomOccupied(room);
    final tenant = room['tenant_name']?.toString().trim() ?? '';
    final roomName = room['room_name']?.toString().trim().isNotEmpty == true
        ? room['room_name'].toString().trim()
        : 'Kamar';
    final roomId = int.tryParse(room['id']?.toString() ?? '');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  roomName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: KosKuyColors.ink900,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: occupied
                      ? KosKuyColors.sun50
                      : KosKuyColors.accent50,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  occupied ? 'Terisi' : 'Kosong',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: occupied
                        ? KosKuyColors.sun600
                        : KosKuyColors.accent700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            occupied
                ? (tenant.isNotEmpty
                    ? 'Penghuni: $tenant'
                    : 'Sedang dihuni')
                : 'Tersedia untuk disewakan',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12.5,
              color: KosKuyColors.ink500,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: KosKuyColors.ink100),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton(
                onPressed: () => _showRoomDialog(room: room),
                style: OutlinedButton.styleFrom(
                  foregroundColor: KosKuyColors.ink900,
                  backgroundColor: Colors.white,
                  side: const BorderSide(color: KosKuyColors.ink200),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 7,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const StadiumBorder(),
                ),
                child: const Text(
                  'Edit',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (roomId != null) ...[
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _deleteRoom(roomId, roomName),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _rose700,
                    backgroundColor: _rose50,
                    side: const BorderSide(color: _rose200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    shape: const StadiumBorder(),
                  ),
                  child: const Text(
                    'Hapus',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCard() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 56),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: const Center(
        child: CircularProgressIndicator(color: KosKuyColors.brand600),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Column(
        children: [
          const Text(
            'Gagal memuat data kamar',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: KosKuyColors.ink900,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 12.5,
              color: KosKuyColors.ink500,
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _loadMonitoring,
            style: ElevatedButton.styleFrom(
              backgroundColor: KosKuyColors.brand600,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: const StadiumBorder(),
            ),
            child: const Text(
              'Coba Lagi',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyCard(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: KosKuyColors.ink100),
        boxShadow: KosKuyColors.shadowSoft,
      ),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 13,
          color: KosKuyColors.ink500,
        ),
      ),
    );
  }
}