import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/recognition/text_to_sign_engine.dart';
import '../core/speech/device_speech_service.dart';
import '../data_store.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'fullscreen_display_screen.dart';
import 'text_to_sign_screen.dart';

enum _ChatSender { deaf, partner }

class _ChatTurn {
  const _ChatTurn({
    required this.sender,
    required this.text,
    required this.time,
  });

  final _ChatSender sender;
  final String text;
  final DateTime time;
}

/// Layar komunikasi tatap muka 2 arah:
/// - Arah 1 (Isyarat -> Teks & Suara): kamera menerjemahkan isyarat dan dapat
///   langsung dibacakan dengan suara atau ditampilkan besar.
/// - Arah 2 (Suara / Teks -> Isyarat): lawan bicara berbicara lewat mikrofon
///   atau mengetik, otomatis menjadi teks dan kartu gambar isyarat BISINDO.
class TwoWayChatScreen extends StatefulWidget {
  const TwoWayChatScreen({
    super.key,
    this.initialSignedText,
    this.initialPartnerText,
  });

  final String? initialSignedText;
  final String? initialPartnerText;

  @override
  State<TwoWayChatScreen> createState() => _TwoWayChatScreenState();
}

class _TwoWayChatScreenState extends State<TwoWayChatScreen> {
  final TextEditingController _replyCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final List<_ChatTurn> _turns = [];

  bool _autoSpeak = true;
  bool _listening = false;
  String _draft = '';

  @override
  void initState() {
    super.initState();
    final initialSigned = widget.initialSignedText?.trim() ?? '';
    if (initialSigned.isNotEmpty) {
      _turns.add(
        _ChatTurn(
          sender: _ChatSender.deaf,
          text: initialSigned,
          time: DateTime.now(),
        ),
      );
    }
    final initialPartner = widget.initialPartnerText?.trim() ?? '';
    if (initialPartner.isNotEmpty) {
      _turns.add(
        _ChatTurn(
          sender: _ChatSender.partner,
          text: initialPartner,
          time: DateTime.now(),
        ),
      );
    }
  }

  @override
  void dispose() {
    unawaited(DeviceSpeechService.stopSpeaking());
    _replyCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _speak(String text) async {
    try {
      final ok = await DeviceSpeechService.speak(text);
      if (!ok && mounted && !DeviceSpeechService.isSupported) {
        _show('Pemutar suara tersedia di perangkat Android.');
      }
    } catch (error) {
      if (!mounted) return;
      _show('Suara baca belum tersedia: $error');
    }
  }

  Future<void> _openSignCamera() async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => const CameraScreen(returnToChat: true),
      ),
    );
    final clean = result?.trim() ?? '';
    if (clean.isEmpty || !mounted) return;

    setState(() {
      _turns.add(
        _ChatTurn(
          sender: _ChatSender.deaf,
          text: clean,
          time: DateTime.now(),
        ),
      );
    });
    _scrollToBottom();
    if (_autoSpeak) {
      unawaited(_speak(clean));
    }
  }

  void _sendPartnerReply([String? overrideText]) {
    final text = (overrideText ?? _replyCtrl.text).trim();
    if (text.isEmpty) return;

    HapticFeedback.selectionClick();
    if (overrideText == null) {
      _replyCtrl.clear();
    }
    setState(() {
      if (overrideText == null) _draft = '';
      _turns.add(
        _ChatTurn(
          sender: _ChatSender.partner,
          text: text,
          time: DateTime.now(),
        ),
      );
    });
    FocusScope.of(context).unfocus();
    _scrollToBottom();
  }

  Future<void> _listenVoiceReply() async {
    if (_listening) return;
    if (!DeviceSpeechService.isSupported) {
      _show('Input mikrofon tersedia di Android. Ketik balasan di kolom bawah.');
      return;
    }

    setState(() => _listening = true);
    try {
      final transcript = await DeviceSpeechService.listen();
      if (!mounted) return;
      if (transcript != null && transcript.isNotEmpty) {
        _sendPartnerReply(transcript);
      }
    } catch (error) {
      if (!mounted) return;
      _show('Gagal merekam suara: $error. Silakan ketik balasan.');
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  void _openFullscreen(String text) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenDisplayScreen(
          text: text,
          subtitle: 'Obrolan 2 Arah · Gestura',
        ),
      ),
    );
  }

  void _clearConversation() {
    if (_turns.isEmpty) return;
    setState(() => _turns.clear());
  }

  void _show(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Obrolan 2 Arah'),
        actions: [
          IconButton(
            tooltip: _autoSpeak
                ? 'Suara otomatis aktif'
                : 'Suara otomatis nonaktif',
            onPressed: () {
              setState(() => _autoSpeak = !_autoSpeak);
              _show(
                _autoSpeak
                    ? 'Hasil kamera otomatis dibacakan.'
                    : 'Suara otomatis dimatikan.',
              );
            },
            icon: Icon(
              _autoSpeak
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_outlined,
            ),
          ),
          if (_turns.isNotEmpty)
            IconButton(
              tooltip: 'Bersihkan obrolan',
              onPressed: _clearConversation,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: _turns.isEmpty
                ? _EmptyTwoWayGuide(onOpenCamera: _openSignCamera)
                : ListenableBuilder(
                    listenable: AppData.instance,
                    builder: (context, _) {
                      final words = AppData.instance.words;
                      return ListView.separated(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screen,
                          AppSpacing.md,
                          AppSpacing.screen,
                          AppSpacing.lg,
                        ),
                        itemCount: _turns.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.md),
                        itemBuilder: (context, index) {
                          final turn = _turns[index];
                          if (turn.sender == _ChatSender.deaf) {
                            return _DeafTurnBubble(
                              turn: turn,
                              onSpeak: () => _speak(turn.text),
                              onFullscreen: () => _openFullscreen(turn.text),
                            );
                          }
                          final plan = buildTextToSignPlan(turn.text, words);
                          return _PartnerTurnBubble(
                            turn: turn,
                            plan: plan,
                            onOpenSignSteps: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    TextToSignScreen(initialQuery: turn.text),
                              ),
                            ),
                            onFullscreen: () => _openFullscreen(turn.text),
                          );
                        },
                      );
                    },
                  ),
          ),
          Container(
            decoration: BoxDecoration(
              color: p.surface,
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                child: Row(
                  children: [
                    Tooltip(
                      message: 'Isyarat lewat Kamera',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _openSignCamera,
                        child: Container(
                          height: 46,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: p.navyCard,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.photo_camera_outlined,
                                color: Colors.white,
                                size: 20,
                              ),
                              SizedBox(width: 6),
                              Text(
                                'Isyarat',
                                style: TextStyle(
                                  fontFamily: AppText.fontFamily,
                                  color: Colors.white,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _replyCtrl,
                        textInputAction: TextInputAction.send,
                        textCapitalization: TextCapitalization.sentences,
                        onChanged: (v) => setState(() => _draft = v),
                        onSubmitted: (_) => _sendPartnerReply(),
                        decoration: InputDecoration(
                          hintText: 'Balas teks / suara...',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: p.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(color: p.border),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (_draft.trim().isEmpty)
                      CircleIconButton(
                        icon: _listening
                            ? Icons.graphic_eq_rounded
                            : Icons.mic_none_rounded,
                        tooltip: 'Bicara lewat mikrofon',
                        background: p.primarySoft,
                        foreground: p.primary,
                        borderColor: Colors.transparent,
                        size: 46,
                        onTap: _listenVoiceReply,
                      )
                    else
                      CircleIconButton(
                        icon: Icons.send_rounded,
                        tooltip: 'Kirim balasan',
                        background: AppColors.primary,
                        foreground: Colors.white,
                        borderColor: Colors.transparent,
                        size: 46,
                        onTap: () => _sendPartnerReply(),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyTwoWayGuide extends StatelessWidget {
  const _EmptyTwoWayGuide({required this.onOpenCamera});

  final VoidCallback onOpenCamera;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconBadge(
              Icons.swap_horiz_rounded,
              size: 56,
              background: p.primarySoft,
              foreground: p.primary,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Obrolan 2 Arah',
              style: AppText.heading.copyWith(color: p.ink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              'Gunakan Isyarat untuk kamera & suara, atau balas lewat mikrofon dan teks di bawah.',
              style: AppText.caption.copyWith(color: p.muted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            FilledButton.icon(
              onPressed: onOpenCamera,
              icon: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Mulai Kamera'),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeafTurnBubble extends StatelessWidget {
  const _DeafTurnBubble({
    required this.turn,
    required this.onSpeak,
    required this.onFullscreen,
  });

  final _ChatTurn turn;
  final VoidCallback onSpeak;
  final VoidCallback onFullscreen;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.82,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 10),
          decoration: BoxDecoration(
            color: p.navyCard,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(18),
              bottomRight: Radius.circular(6),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Isyarat',
                style: TextStyle(
                  fontFamily: AppText.fontFamily,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Colors.white.withValues(alpha: 0.65),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                turn.text,
                style: const TextStyle(
                  fontFamily: AppText.fontFamily,
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _MiniDarkAction(
                    icon: Icons.volume_up_rounded,
                    label: 'Bacakan',
                    onTap: onSpeak,
                  ),
                  const SizedBox(width: 8),
                  _MiniDarkAction(
                    icon: Icons.open_in_full_rounded,
                    label: 'Besar',
                    onTap: onFullscreen,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniDarkAction extends StatelessWidget {
  const _MiniDarkAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: Colors.white),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontFamily: AppText.fontFamily,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PartnerTurnBubble extends StatelessWidget {
  const _PartnerTurnBubble({
    required this.turn,
    required this.plan,
    required this.onOpenSignSteps,
    required this.onFullscreen,
  });

  final _ChatTurn turn;
  final TextToSignPlan plan;
  final VoidCallback onOpenSignSteps;
  final VoidCallback onFullscreen;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final previewSteps = plan.steps.take(4).toList(growable: false);

    return Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.86,
        ),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
              bottomRight: Radius.circular(18),
            ),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Lawan Bicara',
                    style: AppText.caption.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: p.primary,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: onFullscreen,
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.open_in_full_rounded,
                        size: 14,
                        color: p.muted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                turn.text,
                style: TextStyle(
                  fontFamily: AppText.fontFamily,
                  color: p.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.35,
                ),
              ),
              if (previewSteps.isNotEmpty) ...[
                const SizedBox(height: 10),
                SizedBox(
                  height: 68,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: previewSteps.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final step = previewSteps[index];
                      final word = step.word;
                      return GestureDetector(
                        onTap: onOpenSignSteps,
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 46,
                                height: 46,
                                child: word != null && word.hasImage
                                    ? SignImageView(
                                        imageUrl: word.imageUrl,
                                        fit: BoxFit.cover,
                                        fallbackLabel: step.displayLabel,
                                      )
                                    : Container(
                                        color: p.primarySoft,
                                        alignment: Alignment.center,
                                        child: Text(
                                          step.displayLabel,
                                          style: TextStyle(
                                            fontFamily: AppText.fontFamily,
                                            fontWeight: FontWeight.w700,
                                            color: p.primary,
                                          ),
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              step.displayLabel,
                              style: AppText.caption.copyWith(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: p.ink,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: onOpenSignSteps,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      'Lihat ${plan.steps.length} langkah isyarat ->',
                      style: TextStyle(
                        fontFamily: AppText.fontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
