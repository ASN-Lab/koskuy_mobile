import 'dart:async';

import 'package:flutter/material.dart';

import '../services/api_service.dart';
import '../services/chat_service.dart';
import '../theme/app_theme.dart';

class ChatScreen extends StatefulWidget {
  final int? conversationId;
  final int kosId;
  final int ownerId;
  final int? studentId;
  final String listingType;
  final String recipientName;
  final String? listingTitle;
  final bool? isRecipientOnline;
  final String? recipientLastSeen;

  const ChatScreen({
    super.key,
    this.conversationId,
    required this.kosId,
    required this.ownerId,
    this.studentId,
    this.listingType = 'kos',
    required this.recipientName,
    this.listingTitle,
    this.isRecipientOnline,
    this.recipientLastSeen,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<String> _quickQuestions = const [
    'Halo, apakah kamar kos masih tersedia?',
    'Boleh tanya biaya listrik dan airnya?',
    'Kapan saya bisa survei lokasi kos?',
  ];

  var _messages = <dynamic>[];
  int? _conversationId;
  int? _currentUserId;

  bool _isLoading = true;
  bool _isSending = false;
  bool _isFetching = false;
  bool _hasText = false;

  bool? _isOnlineFromPayload;
  DateTime? _lastSeenFromPayload;

  String? _errorMessage;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _conversationId = widget.conversationId;
    _isOnlineFromPayload = widget.isRecipientOnline;
    _lastSeenFromPayload = _parseDate(widget.recipientLastSeen);

    _messageController.addListener(() {
      final hasText = _messageController.text.trim().isNotEmpty;
      if (hasText != _hasText) {
        setState(() => _hasText = hasText);
      }
    });
    _initializeChat();
  }

  int? _extractId(dynamic source) {
    if (source == null) return null;
    if (source is int) return source > 0 ? source : null;
    if (source is String) {
      final parsed = int.tryParse(source.trim());
      return (parsed != null && parsed > 0) ? parsed : null;
    }
    if (source is Map) {
      return _extractId(source['id']) ??
          _extractId(source['user']) ??
          _extractId(source['data']);
    }
    return null;
  }

  Future<void> _loadCurrentUserId() async {
    try {
      final me = await ApiService.getMe();
      _currentUserId = _extractId(me);
    } catch (_) {
      // Fallback jika /me gagal
    }
  }

  Future<void> _initializeChat() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await _loadCurrentUserId();

      var id = _conversationId;
      if (id == null) {
        id = await _chatService.createKosConversation(
          kosId: widget.kosId,
          ownerId: widget.ownerId,
          studentId: widget.studentId,
        );
      }

      if (!mounted) return;

      setState(() {
        _conversationId = id;
      });

      await _fetchMessages(force: true);

      if (!mounted) return;

      _timer?.cancel();
      _timer = Timer.periodic(
        const Duration(seconds: 3),
        (_) => _fetchMessages(),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _fetchMessages({bool force = false}) async {
    final id = _conversationId;
    if (id == null) return;
    if (_isFetching && !force) return;

    _isFetching = true;

    try {
      final messages = await _chatService.getMessages(id);
      if (!mounted) return;

      final previousLength = _messages.length;
      _extractPresenceFromMessages(messages);

      setState(() {
        _messages = messages;
        _errorMessage = null;
      });

      if (messages.length > previousLength || force) {
        _scrollToBottom();
      }
    } catch (e) {
      if (!mounted) return;
      if (_messages.isEmpty) {
        setState(() {
          _errorMessage = e.toString().replaceFirst('Exception: ', '');
        });
      }
    } finally {
      _isFetching = false;
    }
  }

  void _extractPresenceFromMessages(List<dynamic> messages) {
    DateTime? latestPartnerActivity;
    final myIdStr = _currentUserId?.toString().trim();

    for (final raw in messages) {
      if (raw is! Map) continue;
      final senderId = raw['sender_id']?.toString().trim();
      final isPartner = myIdStr != null && myIdStr.isNotEmpty
          ? (senderId != null && senderId.isNotEmpty && senderId != myIdStr)
          : false;

      if (isPartner) {
        final sentAt = _parseDate(raw['created_at']);
        if (sentAt != null &&
            (latestPartnerActivity == null ||
                sentAt.isAfter(latestPartnerActivity))) {
          latestPartnerActivity = sentAt;
        }

        final sender = raw['sender'];
        if (sender is Map) {
          if (sender['is_online'] is bool) {
            _isOnlineFromPayload = sender['is_online'] as bool;
          }
          final lastSeen = _parseDate(
            sender['last_seen_at'] ?? sender['last_active_at'],
          );
          if (lastSeen != null) {
            _lastSeenFromPayload = lastSeen;
          }
        }
      }
    }

    if (_lastSeenFromPayload == null && latestPartnerActivity != null) {
      _lastSeenFromPayload = latestPartnerActivity;
    }
  }

  bool get _isRecipientOnlineNow {
    if (_isOnlineFromPayload != null) {
      return _isOnlineFromPayload!;
    }
    if (_lastSeenFromPayload != null) {
      final diff = DateTime.now().difference(_lastSeenFromPayload!);
      return diff.inMinutes >= 0 && diff.inMinutes < 5;
    }
    return false;
  }

  String get _presenceStatusText {
    if (_isRecipientOnlineNow) {
      return 'Online';
    }

    final lastSeen = _lastSeenFromPayload;
    if (lastSeen == null) {
      return 'Offline';
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(lastSeen.year, lastSeen.month, lastSeen.day);

    final hour = lastSeen.hour.toString().padLeft(2, '0');
    final minute = lastSeen.minute.toString().padLeft(2, '0');
    final timeStr = '$hour:$minute';

    if (target == today) {
      return 'Terakhir online hari ini, $timeStr';
    }
    if (target == yesterday) {
      return 'Terakhir online kemarin, $timeStr';
    }

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return 'Terakhir online ${lastSeen.day} ${months[lastSeen.month - 1]}, $timeStr';
  }

  Future<void> _sendMessage([String? presetText]) async {
    final text = (presetText ?? _messageController.text).trim();
    if (text.isEmpty || _isSending) return;

    final id = _conversationId;
    if (id == null) return;

    setState(() => _isSending = true);

    try {
      await _chatService.sendMessage(id, text);
      if (!mounted) return;

      if (presetText == null) {
        _messageController.clear();
      }

      await _fetchMessages(force: true);
    } catch (e) {
      if (!mounted) return;

      final cleanError = e.toString().replaceFirst('Exception: ', '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengirim pesan: $cleanError'),
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFDC2626),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSending = false);
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOut,
      );
    });
  }

  bool _isMyMessage(Map<String, dynamic> message) {
    final senderId = message['sender_id']?.toString().trim() ?? '';
    if (_currentUserId != null && _currentUserId! > 0 && senderId.isNotEmpty) {
      return senderId == _currentUserId.toString();
    }
    return false;
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    try {
      return DateTime.parse(value.toString()).toLocal();
    } catch (_) {
      return null;
    }
  }

  String _formatTime(dynamic value) {
    final date = _parseDate(value);
    if (date == null) return '';
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formatDateLabel(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) return 'Hari ini';
    if (target == yesterday) return 'Kemarin';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  bool _shouldShowDateDivider(int index) {
    if (index == 0) return true;
    final current = _parseDate(_messages[index]['created_at']);
    final previous = _parseDate(_messages[index - 1]['created_at']);
    if (current == null || previous == null) return false;

    return current.year != previous.year ||
        current.month != previous.month ||
        current.day != previous.day;
  }

  String get _initial {
    final trimmed = widget.recipientName.trim();
    return trimmed.isEmpty ? 'P' : trimmed[0].toUpperCase();
  }

  PreferredSizeWidget _buildAppBar() {
    final isOnline = _isRecipientOnlineNow;

    return AppBar(
      automaticallyImplyLeading: false,
      leadingWidth: 52,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: IconButton(
          onPressed: () => Navigator.maybePop(context),
          tooltip: 'Kembali',
          icon: const Icon(
            Icons.arrow_back_rounded,
            color: KosKuyColors.ink900,
            size: 22,
          ),
          style: IconButton.styleFrom(
            backgroundColor: KosKuyColors.ink50,
            foregroundColor: KosKuyColors.ink900,
            shape: const CircleBorder(),
          ),
        ),
      ),
      backgroundColor: Colors.white,
      foregroundColor: KosKuyColors.ink900,
      elevation: 0,
      surfaceTintColor: Colors.white,
      titleSpacing: 8,
      title: Row(
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: KosKuyColors.brandGradient,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initial,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (isOnline)
                Positioned(
                  right: -2,
                  bottom: -2,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: KosKuyColors.accent500,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.recipientName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: KosKuyColors.ink900,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: isOnline
                            ? KosKuyColors.accent500
                            : KosKuyColors.ink400,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        widget.listingTitle != null &&
                                widget.listingTitle!.trim().isNotEmpty
                            ? '${widget.listingTitle} • $_presenceStatusText'
                            : _presenceStatusText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isOnline
                              ? KosKuyColors.accent600
                              : KosKuyColors.ink500,
                          fontSize: 12,
                          fontWeight:
                              isOnline ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          color: KosKuyColors.ink100,
          height: 1,
        ),
      ),
    );
  }

  Widget _buildDateDivider(String label) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: KosKuyColors.ink200),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: KosKuyColors.ink500,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessage(dynamic rawMessage) {
    final message = Map<String, dynamic>.from(rawMessage as Map);
    final isMe = _isMyMessage(message);
    final body = message['body']?.toString() ?? '';
    final time = _formatTime(message['created_at']);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(
                color: KosKuyColors.brand50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: KosKuyColors.brand200),
              ),
              alignment: Alignment.center,
              child: Text(
                _initial,
                style: const TextStyle(
                  color: KosKuyColors.brand700,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.75,
              ),
              padding: const EdgeInsets.fromLTRB(15, 11, 14, 9),
              decoration: BoxDecoration(
                color: isMe ? KosKuyColors.brand600 : Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(18),
                  topRight: const Radius.circular(18),
                  bottomLeft: Radius.circular(isMe ? 18 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 18),
                ),
                border:
                    isMe ? null : Border.all(color: KosKuyColors.ink100),
                boxShadow: KosKuyColors.shadowSoft,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      body,
                      style: TextStyle(
                        color: isMe ? Colors.white : KosKuyColors.ink900,
                        fontSize: 13.5,
                        height: 1.48,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (time.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Text(
                      time,
                      style: TextStyle(
                        color: isMe
                            ? Colors.white.withValues(alpha: 0.75)
                            : KosKuyColors.ink400,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      child: Column(
        children: [
          const SizedBox(height: 24),
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: KosKuyColors.brandGradient,
              borderRadius: BorderRadius.circular(18),
            ),
            alignment: Alignment.center,
            child: Text(
              _initial,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Chat dengan ${widget.recipientName}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: KosKuyColors.ink900,
              fontSize: 17,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Diskusikan ketersediaan kamar, detail fasilitas, atau jadwal survei langsung.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: KosKuyColors.ink500,
              fontSize: 13,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 24),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Pertanyaan cepat',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: KosKuyColors.ink500,
              ),
            ),
          ),
          const SizedBox(height: 10),
          for (final question in _quickQuestions) ...[
            InkWell(
              onTap: _isSending ? null : () => _sendMessage(question),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: KosKuyColors.ink200),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        question,
                        style: const TextStyle(
                          color: KosKuyColors.ink800,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      size: 16,
                      color: KosKuyColors.brand600,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: KosKuyColors.ink100),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Tidak dapat memuat percakapan',
                style: TextStyle(
                  color: KosKuyColors.ink900,
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _errorMessage ?? 'Terjadi kesalahan saat menghubungkan chat.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: KosKuyColors.ink500,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 18),
              ElevatedButton(
                onPressed: _initializeChat,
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
        ),
      ),
    );
  }

  Widget _buildInput() {
    final canSend = _hasText && !_isSending && _conversationId != null;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        border: const Border(
          top: BorderSide(color: KosKuyColors.ink100),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF101828).withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: KosKuyColors.ink50,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: KosKuyColors.ink200),
                ),
                child: TextField(
                  controller: _messageController,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  style: const TextStyle(
                    fontSize: 14,
                    color: KosKuyColors.ink900,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Tulis pesan...',
                    hintStyle: TextStyle(
                      color: KosKuyColors.ink400,
                      fontSize: 13.5,
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 12,
                    ),
                    border: InputBorder.none,
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              width: 46,
              height: 46,
              child: ElevatedButton(
                onPressed: canSend ? () => _sendMessage() : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: KosKuyColors.brand600,
                  disabledBackgroundColor: KosKuyColors.ink200,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: EdgeInsets.zero,
                  shape: const CircleBorder(),
                ),
                child: _isSending
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        size: 19,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: KosKuyColors.ink50,
      appBar: _buildAppBar(),
      body: Column(
        children: [
          Expanded(
            child: _isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: KosKuyColors.brand600,
                      strokeWidth: 2.5,
                    ),
                  )
                : _conversationId == null
                    ? _buildErrorState()
                    : _messages.isEmpty
                        ? _buildEmptyState()
                        : ListView.builder(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                            itemCount: _messages.length,
                            itemBuilder: (context, index) {
                              final message = _messages[index];
                              final showDate = _shouldShowDateDivider(index);
                              final parsedDate =
                                  _parseDate(message['created_at']);

                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (showDate && parsedDate != null)
                                    _buildDateDivider(
                                      _formatDateLabel(parsedDate),
                                    ),
                                  _buildMessage(message),
                                ],
                              );
                            },
                          ),
          ),
          _buildInput(),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}