import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import 'film_detail_screen.dart';

class _ChatBubble {
  final bool isUser;
  final String text;
  final String? modelUsed;
  final List<MovieModel> movies;
  _ChatBubble({required this.isUser, required this.text, this.modelUsed, this.movies = const []});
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
  final List<_ChatBubble> _messages = [
    _ChatBubble(
      isUser: false,
      text: 'Welcome to English Cinema Concierge. I am your Gemini-powered AI film advisor. Ask me for personalized recommendations, showtimes, refund policy, or your active bookings!',
    ),
  ];
  bool _thinking = false;
  String _selectedModel = 'gemini-3.8-flash';
  static const List<String> _models = [
    'gemini-3.5-flash-lite',
    'gemini-3.8-flash',
    'gemini-4-hydrogen',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.initialPrompt != null && widget.initialPrompt!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _send(widget.initialPrompt!));
    }
  }

  Future<void> _send(String prompt) async {
    final text = prompt.trim();
    if (text.isEmpty || _thinking) return;
    _ctrl.clear();
    setState(() {
      _messages.add(_ChatBubble(isUser: true, text: text));
      _thinking = true;
    });
    _scrollToBottom();

    try {
      final res = await ApiClient.instance.aiChat(
        text,
        location: ApiClient.instance.selectedLocation,
        model: _selectedModel,
      );
      final reply = (res['reply'] ?? 'Done.').toString();
      final modelUsed = res['model_used']?.toString();
      final cfg = (res['config'] as Map<String, dynamic>?) ?? {};
      final recIds = List<String>.from(cfg['recommended_movie_ids'] ?? []);
      final byId = {for (final m in widget.allMovies) m.id: m};
      final matchedMovies = recIds.where(byId.containsKey).map((id) => byId[id]!).toList();

      if (mounted) {
        setState(() {
          _messages.add(_ChatBubble(
            isUser: false,
            text: reply,
            modelUsed: modelUsed,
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
          ));
        });
      }
    } finally {
      if (mounted) setState(() { _thinking = false; });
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

  @override
  Widget build(BuildContext context) {
    const quickPrompts = [
      'Recommend a movie based on my bookmarks',
      'What are the 60m refund & seat hold rules?',
      'Check my recent orders status',
      'Top sci-fi or action films playing this week',
    ];

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(60),
        child: ClipRect(
          child: BackdropFilter(
            filter: ColorFilter.mode(Colors.transparent, BlendMode.srcOver), // Glass backdrop
            child: AppBar(
              backgroundColor: AppTheme.glassSurface,
              title: Row(
                children: [
                  const Icon(Icons.auto_awesome, size: 20, color: AppTheme.emerald),
                  const SizedBox(width: 8),
                  Text('AI // CONCIERGE', style: AppTheme.eyebrow(fontSize: 13, color: AppTheme.inkPrimary)),
                ],
              ),
              actions: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
                  decoration: BoxDecoration(
                    color: AppTheme.slotRecessed,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppTheme.border),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedModel,
                      dropdownColor: AppTheme.surface,
                      icon: const Icon(Icons.arrow_drop_down, size: 18, color: AppTheme.inkPrimary),
                      style: AppTheme.monoTabular(fontSize: 11, fontWeight: FontWeight.w600, color: AppTheme.inkPrimary),
                      items: _models
                          .map((m) => DropdownMenuItem(value: m, child: Text(m, style: AppTheme.monoTabular(fontSize: 11, color: AppTheme.inkPrimary))))
                          .toList(),
                      onChanged: (v) => setState(() { _selectedModel = v ?? _selectedModel; }),
                    ),
                  ),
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
              padding: const EdgeInsets.all(16),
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
                        children: const [
                          SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.emerald)),
                          SizedBox(width: 10),
                          Text('Gemini AI is analyzing...', style: TextStyle(color: AppTheme.inkSecondary, fontSize: 13)),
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
                      color: msg.isUser ? const Color(0x1F34D399) : AppTheme.surface, // 12% translucent emerald for user
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(
                        color: msg.isUser ? const Color(0x4034D399) : AppTheme.borderCrisp, // 25% emerald border for user
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.text,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.4,
                            color: AppTheme.inkPrimary,
                          ),
                        ),
                        if (msg.modelUsed != null) ...[
                          const SizedBox(height: 8),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.bolt, size: 12, color: AppTheme.emerald),
                              const SizedBox(width: 4),
                              Text(
                                'Engine: ${msg.modelUsed}',
                                style: AppTheme.monoTabular(fontSize: 10, fontWeight: FontWeight.w600, color: AppTheme.inkMuted),
                              ),
                            ],
                          ),
                        ],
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
                                            bottom: 0, left: 0, right: 0,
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
          // Input Bar with Glass backdrop
          ClipRect(
            child: BackdropFilter(
              filter: ColorFilter.mode(Colors.transparent, BlendMode.srcOver),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: AppTheme.glassSurface,
                  border: const Border(top: BorderSide(color: AppTheme.border)),
                ),
                child: SafeArea(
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
                              hintText: 'Ask Gemini AI concierge anything...',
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
        ],
      ),
    );
  }
}
