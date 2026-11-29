import 'dart:async';
import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'film_detail_screen.dart';

class _ChatBubble {
  final bool isUser;
  final String text;
  final String timeStr;
  final List<MovieModel> movies;
  _ChatBubble({
    required this.isUser,
    required this.text,
    required this.timeStr,
    this.movies = const [],
  });
}

class AiAssistantScreen extends StatefulWidget {
  final List<MovieModel> allMovies;
  final Set<String> bookmarkedIds;
  final String? initialPrompt;

  const AiAssistantScreen({
    super.key,
    required this.allMovies,
    required this.bookmarkedIds,
    this.initialPrompt,
  });

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> {
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();

  static String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  final List<_ChatBubble> _messages = [
    _ChatBubble(
      isUser: false,
      text: 'Welcome to CineAI Malaysia. I am your autonomous cinema advisor. Ask me for personalized recommendations, showtimes, refund policy, or your active bookings!',
      timeStr: _formatTime(DateTime.now()),
    ),
  ];

  bool _thinking = false;
  int _thinkingStep = 0;
  bool _isSeatQuery = false;
  Timer? _thinkingTimer;

  @override
  void initState() {
    super.initState();
    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(widget.initialPrompt!));
    }
  }

  @override
  void dispose() {
    _thinkingTimer?.cancel();
    _ctrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<Map<String, dynamic>> _callCineAiWithFallback(String text) async {
    final loc = ApiClient.instance.selectedLocation;
    try {
      return await ApiClient.instance.aiChat(
        text,
        location: loc,
        model: 'gemini-4-hydrogen',
      );
    } catch (_) {
      try {
        return await ApiClient.instance.aiChat(
          text,
          location: loc,
          model: 'gemini-3.5-flash',
        );
      } catch (_) {
        return await ApiClient.instance.aiChat(
          text,
          location: loc,
        );
      }
    }
  }

  Future<void> _send(String prompt) async {
    final text = prompt.trim();
    if (text.isEmpty || _thinking) return;
    _ctrl.clear();

    final lower = text.toLowerCase();
    final seatIntent = lower.contains('seat') ||
        lower.contains('row') ||
        lower.contains('vip') ||
        lower.contains('选座') ||
        lower.contains('座位');

    _thinkingTimer?.cancel();
    setState(() {
      _messages.add(_ChatBubble(
        isUser: true,
        text: text,
        timeStr: _formatTime(DateTime.now()),
      ));
      _thinking = true;
      _thinkingStep = 0;
      _isSeatQuery = seatIntent;
    });
    _scrollToBottom();

    _thinkingTimer = Timer.periodic(const Duration(milliseconds: 1600), (_) {
      if (!mounted || !_thinking) return;
      setState(() {
        _thinkingStep = (_thinkingStep + 1) % 2;
      });
    });

    try {
      final res = await _callCineAiWithFallback(text);
      final reply = (res['reply'] ?? 'Done.').toString();
      final cfg = (res['config'] as Map<String, dynamic>?) ?? {};
      final recIds = List<String>.from(cfg['recommended_movie_ids'] ?? []);
      final byId = {for (final m in widget.allMovies) m.id: m};
      final matchedMovies = recIds.where(byId.containsKey).map((id) => byId[id]!).toList();

      if (mounted) {
        setState(() {
          _messages.add(_ChatBubble(
            isUser: false,
            text: reply,
            timeStr: _formatTime(DateTime.now()),
            movies: matchedMovies,
          ));
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(_ChatBubble(
            isUser: false,
            text: 'Error: ${e.toString().replaceFirst("Exception: ", "")}',
            timeStr: _formatTime(DateTime.now()),
          ));
        });
      }
    } finally {
      _thinkingTimer?.cancel();
      _thinkingTimer = null;
      if (mounted) {
        setState(() {
          _thinking = false;
        });
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollCtrl.hasClients) {
        _scrollCtrl.animateTo(
          _scrollCtrl.position.maxScrollExtent + 140,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String get _thinkingLabel {
    if (_thinkingStep == 0) {
      return _isSeatQuery
          ? 'CineAI is checking showtimes & hall layout...'
          : 'CineAI is checking showtimes...';
    }
    return 'CineAI is finding your best options...';
  }

  @override
  Widget build(BuildContext context) {
    const quickPrompts = [
      'Recommend a movie based on my bookmarks',
      'What are the 60m refund & seat hold rules?',
      'Check my recent orders status',
      'Top sci-fi or action films playing this week',
    ];

    final media = MediaQuery.of(context);
    final isWide = media.size.width >= 768;
    final keyboardOpen = media.viewInsets.bottom > 0;
    final dockClearance = (!isWide && !keyboardOpen) ? (media.padding.bottom + 92.0) : 0.0;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: ClipRect(
          child: BackdropFilter(
            filter: const ColorFilter.mode(Colors.transparent, BlendMode.srcOver),
            child: AppBar(
              backgroundColor: AppTheme.glassSurface,
              title: Row(
                children: [
                  const Icon(Icons.auto_awesome, size: 20, color: AppTheme.emerald),
                  const SizedBox(width: 8),
                  Text('CineAI', style: AppTheme.eyebrow(fontSize: 14, color: AppTheme.inkPrimary)),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: 'Clear Conversation',
                  icon: const Icon(Icons.delete_sweep_outlined, size: 20, color: AppTheme.inkSecondary),
                  onPressed: _thinking
                      ? null
                      : () {
                          setState(() {
                            _messages
                              ..clear()
                              ..add(_ChatBubble(
                                isUser: false,
                                text: 'Conversation cleared. Ask CineAI about showtimes, seats, or recommendations!',
                                timeStr: _formatTime(DateTime.now()),
                              ));
                          });
                        },
                ),
              ],
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          // Quick prompt chips header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: AppTheme.canvasMuted,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: quickPrompts
                    .map((q) => Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            backgroundColor: AppTheme.surface,
                            side: const BorderSide(color: AppTheme.border),
                            label: Text(q, style: const TextStyle(fontSize: 12, color: AppTheme.inkPrimary)),
                            onPressed: () => _send(q),
                          ),
                        ))
                    .toList(),
              ),
            ),
          ),
          // Messages list
          Expanded(
            child: ListView.builder(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
              itemCount: _messages.length + (_thinking ? 1 : 0),
              itemBuilder: (_, i) {
                if (_thinking && i == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.emerald),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            _thinkingLabel,
                            style: const TextStyle(color: AppTheme.inkSecondary, fontSize: 13),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[i];
                return Align(
                  alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 520),
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: msg.isUser ? const Color(0x1F34D399) : AppTheme.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(
                        color: msg.isUser ? const Color(0x4034D399) : AppTheme.borderCrisp,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.text,
                          style: const TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: AppTheme.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            msg.timeStr,
                            style: AppTheme.monoTabular(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ),
                        if (msg.movies.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          const Divider(color: AppTheme.borderSubtle),
                          const SizedBox(height: 6),
                          Text('RECOMMENDED MOVIES', style: AppTheme.eyebrow(fontSize: 10, color: AppTheme.emerald)),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 90,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              itemCount: msg.movies.length,
                              itemBuilder: (_, mIdx) {
                                final mov = msg.movies[mIdx];
                                return Container(
                                  width: 70,
                                  margin: const EdgeInsets.only(right: 8),
                                  decoration: BoxDecoration(
                                    color: AppTheme.surfaceAlt,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.border),
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => FilmDetailScreen(
                                            movie: mov,
                                            initiallyBookmarked: widget.bookmarkedIds.contains(mov.id),
                                          ),
                                        ),
                                      );
                                    },
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: Stack(
                                        fit: StackFit.expand,
                                        children: [
                                          Image.network(
                                            mov.posterUrl ?? '',
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, _, _) => const Icon(Icons.movie, color: AppTheme.inkMuted),
                                          ),
                                          Positioned(
                                            bottom: 0,
                                            left: 0,
                                            right: 0,
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              color: Colors.black54,
                                              child: Text(
                                                mov.title,
                                                style: const TextStyle(fontSize: 9, color: Colors.white, fontWeight: FontWeight.w600),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.center,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // Input Bar with Glass backdrop & Dock/Keyboard clearance
          AnimatedPadding(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOut,
            padding: EdgeInsets.only(bottom: dockClearance),
            child: ClipRect(
              child: BackdropFilter(
                filter: const ColorFilter.mode(Colors.transparent, BlendMode.srcOver),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  decoration: BoxDecoration(
                    color: AppTheme.glassSurface,
                    border: const Border(top: BorderSide(color: AppTheme.border)),
                  ),
                  child: SafeArea(
                    top: false,
                    bottom: !keyboardOpen,
                    child: Row(
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppTheme.slotRecessed,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppTheme.border),
                            ),
                            child: TextField(
                              controller: _ctrl,
                              style: const TextStyle(fontSize: 14, color: AppTheme.inkPrimary),
                              decoration: const InputDecoration(
                                hintText: 'Ask CineAI about showtimes or tickets...',
                                hintStyle: TextStyle(color: AppTheme.inkDim, fontSize: 13),
                                border: InputBorder.none,
                                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              ),
                              onSubmitted: _send,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 48,
                          height: 48,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.emerald,
                              foregroundColor: AppTheme.obsidianInk,
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () => _send(_ctrl.text),
                            child: const Icon(Icons.arrow_upward, size: 22),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
