import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';
import 'chat_screen.dart';

class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key});

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  bool _isLoading = true;
  String? _error;
  int _myUserId = 0;
  List _conversations = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  int _parseInt(dynamic val) {
    if (val == null) return 0;
    if (val is int) return val;
    return int.tryParse(val.toString().trim()) ?? 0;
  }

  int _extractUserId(dynamic source) {
    if (source is! Map) return 0;
    final map = Map<String, dynamic>.from(source);

    final directId = _parseInt(map['id']);
    if (directId > 0) return directId;

    if (map['user'] is Map) {
      final userId = _parseInt((map['user'] as Map)['id']);
      if (userId > 0) return userId;
    }

    if (map['data'] is Map) {
      final dataMap = Map<String, dynamic>.from(map['data'] as Map);
      final dataId = _parseInt(dataMap['id']);
      if (dataId > 0) return dataId;

      if (dataMap['user'] is Map) {
        final nestedUserId = _parseInt((dataMap['user'] as Map)['id']);
        if (nestedUserId > 0) return nestedUserId;
      }
    }

    return 0;
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final results = await Future.wait([
        ApiService.getMe(),
        ApiService.getConversations(),
      ]);

      final myId = _extractUserId(results[0]);

      if (!mounted) return;
      setState(() {
        _myUserId = myId;
        _conversations = results[1] as List;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  String _formatTime(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    final dt = DateTime.tryParse(raw)?.toLocal();
    if (dt == null) return '';
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Pesan Masuk',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: KosKuyColors.ink900,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: KosKuyColors.brand600,
        onRefresh: _loadData,
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: KosKuyColors.brand600),
              )
            : _error != null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          ElevatedButton(
                            onPressed: _loadData,
                            child: const Text('Coba Lagi'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _conversations.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 120),
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 48,
                            color: KosKuyColors.ink400,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Belum ada percakapan masuk.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: KosKuyColors.ink500,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _conversations.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, idx) {
                          final conv = Map<String, dynamic>.from(
                            _conversations[idx],
                          );
                          final convId = _parseInt(conv['id']);

                          final student = conv['student'] is Map
                              ? Map<String, dynamic>.from(
                                  conv['student'] as Map,
                                )
                              : <String, dynamic>{};
                          final owner = conv['owner'] is Map
                              ? Map<String, dynamic>.from(
                                  conv['owner'] as Map,
                                )
                              : <String, dynamic>{};
                          final listing = conv['listing'] is Map
                              ? Map<String, dynamic>.from(
                                  conv['listing'] as Map,
                                )
                              : <String, dynamic>{};

                          final studentId = _parseInt(
                            conv['student_id'] ?? student['id'],
                          );
                          final ownerId = _parseInt(
                            conv['owner_id'] ?? owner['id'],
                          );

                          final bool isAmOwner =
                              _myUserId > 0 && _myUserId == ownerId;
                          final bool isAmStudent = !isAmOwner &&
                              _myUserId > 0 &&
                              _myUserId == studentId;

                          final partner = isAmStudent ? owner : student;
                          final partnerName =
                              partner['name']?.toString().trim().isNotEmpty ==
                                      true
                                  ? partner['name'].toString().trim()
                                  : (isAmOwner ? 'Mahasiswa' : 'Pemilik Kos');

                          final listingTitle =
                              listing['title']?.toString().trim().isNotEmpty ==
                                      true
                                  ? listing['title'].toString().trim()
                                  : 'Listing Kos';
                          final listingType =
                              conv['listing_type']?.toString() ?? 'kos';
                          final listingId = _parseInt(
                            conv['listing_id'] ?? listing['id'],
                          );
                          final timeLabel = _formatTime(
                            conv['last_message_at']?.toString() ??
                                conv['updated_at']?.toString(),
                          );

                          return InkWell(
                            onTap: () async {
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => ChatScreen(
                                    conversationId: convId > 0 ? convId : null,
                                    kosId: listingId,
                                    ownerId: ownerId,
                                    studentId: studentId > 0 ? studentId : null,
                                    listingType: listingType,
                                    recipientName: partnerName,
                                    listingTitle: listingTitle,
                                  ),
                                ),
                              );
                              _loadData();
                            },
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: KosKuyColors.ink100),
                                boxShadow: KosKuyColors.shadowSoft,
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 22,
                                    backgroundColor: KosKuyColors.brand100,
                                    child: Text(
                                      partnerName.isNotEmpty
                                          ? partnerName[0].toUpperCase()
                                          : 'U',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: KosKuyColors.brand700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                partnerName,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color: KosKuyColors.ink900,
                                                ),
                                              ),
                                            ),
                                            if (timeLabel.isNotEmpty)
                                              Text(
                                                timeLabel,
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  color: KosKuyColors.ink400,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          listingTitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: KosKuyColors.brand600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Icon(
                                    Icons.chevron_right_rounded,
                                    color: KosKuyColors.ink400,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}