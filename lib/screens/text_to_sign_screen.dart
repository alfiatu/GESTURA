import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/auth/auth_service.dart';
import '../core/recognition/text_to_sign_engine.dart';
import '../core/speech/device_speech_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'camera_screen.dart';
import 'fullscreen_display_screen.dart';
import 'two_way_chat_screen.dart';
import 'word_detail_screen.dart';

/// Penerjemah teks atau kalimat menjadi urutan referensi isyarat langkah demi
/// langkah.
///
/// Mendukung:
/// - Frasa & kata dari kamus (mis. "Selamat Pagi", "Terima Kasih", "Makan").
/// - Ejaan jari otomatis A–Z untuk nama atau kata yang belum ada di kamus.
/// - Pemutar urutan otomatis (Normal / Pelan) + tampilan layar penuh untuk
///   komunikasi tatap muka.
class TextToSignScreen extends StatefulWidget {
  const TextToSignScreen({super.key, this.initialQuery});

  /// Jika diisi, teks ini langsung diuraikan saat layar dibuka.
  final String? initialQuery;

  @override
  State<TextToSignScreen> createState() => _TextToSignScreenState();
}

class _TextToSignScreenState extends State<TextToSignScreen> {
  static const _quickPhrases = [
    'Terima Kasih',
    'Tolong',
    'Apa',
    'Di mana',
    'Kamu',
    'Bahagia',
  ];

  late final TextEditingController _controller;
  String _draft = '';
  String _activeQuery = '';
  int _currentStep = 0;
  bool _playing = false;
  bool _slowMode = false;
  bool _listening = false;
  Timer? _playTimer;

  @override
  void initState() {
    super.initState();
    final initial = (widget.initialQuery ?? '').trim();
    _controller = TextEditingController(text: initial);
    _draft = initial;
    _activeQuery = initial;
  }

  @override
  void dispose() {
    _stopAutoPlay();
    _controller.dispose();
    super.dispose();
  }

  void _runQuery([String? text]) {
    _stopAutoPlay();
    if (text != null) {
      _controller.text = text;
      _controller.selection = TextSelection.collapsed(offset: text.length);
      _draft = text;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _activeQuery = _controller.text.trim();
      _currentStep = 0;
    });
  }

  void _clear() {
    _stopAutoPlay();
    _controller.clear();
    setState(() {
      _draft = '';
      _activeQuery = '';
      _currentStep = 0;
    });
  }

  void _stopAutoPlay() {
    _playTimer?.cancel();
    _playTimer = null;
    _playing = false;
  }

  void _togglePlay(int totalSteps) {
    if (totalSteps <= 1) return;
    if (_playing) {
      setState(_stopAutoPlay);
      return;
    }
    if (_currentStep >= totalSteps - 1) {
      _currentStep = 0;
    }
    setState(() => _playing = true);
    _scheduleNextTick(totalSteps);
  }

  void _scheduleNextTick(int totalSteps) {
    _playTimer?.cancel();
    final interval = Duration(milliseconds: _slowMode ? 2600 : 1600);
    _playTimer = Timer.periodic(interval, (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_currentStep >= totalSteps - 1) {
        setState(_stopAutoPlay);
        return;
      }
      setState(() => _currentStep++);
    });
  }

  void _toggleSpeed(int totalSteps) {
    setState(() => _slowMode = !_slowMode);
    if (_playing) {
      _scheduleNextTick(totalSteps);
    }
  }

  void _selectStep(int index) {
    HapticFeedback.selectionClick();
    setState(() => _currentStep = index);
  }

  Future<void> _listenFromMic() async {
    if (_listening) return;
    if (!DeviceSpeechService.isSupported) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Input suara mikrofon tersedia di perangkat Android.',
            ),
          ),
        );
      return;
    }

    setState(() => _listening = true);
    try {
      final spoken = await DeviceSpeechService.listen();
      if (!mounted) return;
      if (spoken != null && spoken.isNotEmpty) {
        _runQuery(spoken);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Gagal mendengar suara: $error')),
        );
    } finally {
      if (mounted) setState(() => _listening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Teks ke Isyarat'),
        actions: [
          IconButton(
            tooltip: 'Lanjutkan ke Obrolan 2 Arah',
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => TwoWayChatScreen(
                  initialPartnerText: _activeQuery.isEmpty ? null : _activeQuery,
                ),
              ),
            ),
            icon: const Icon(Icons.forum_outlined),
          ),
          if (_activeQuery.isNotEmpty)
            IconButton(
              tooltip: 'Tampilkan teks besar ke lawan bicara',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => FullscreenDisplayScreen(
                    text: _activeQuery,
                    subtitle: 'Teks ke Isyarat · Gestura',
                  ),
                ),
              ),
              icon: const Icon(Icons.open_in_full_rounded),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: AppData.instance,
        builder: (context, _) {
          final words = AppData.instance.words;
          final plan = buildTextToSignPlan(_activeQuery, words);
          final safeStep = plan.steps.isEmpty
              ? 0
              : _currentStep.clamp(0, plan.steps.length - 1);

          final suggestions = _draft.trim().isEmpty || _draft.trim() == _activeQuery
              ? const <Word>[]
              : AppData.instance
                    .searchWords(_draft.trim())
                    .where((w) => w.word.length > 1)
                    .take(5)
                    .toList(growable: false);

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.sm,
              AppSpacing.screen,
              AppSpacing.xxl,
            ),
            children: [
              const FieldLabel('Ketik kata atau kalimat'),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.search,
                      onChanged: (value) => setState(() => _draft = value),
                      onSubmitted: (_) => _runQuery(),
                      decoration: InputDecoration(
                        hintText: 'Contoh: Halo, saya mau makan',
                        prefixIcon: const Icon(
                          Icons.translate_rounded,
                          color: AppColors.muted,
                        ),
                        suffixIcon: _draft.isEmpty
                            ? IconButton(
                                tooltip: 'Ucapkan lewat mikrofon',
                                onPressed: _listenFromMic,
                                icon: Icon(
                                  _listening
                                      ? Icons.graphic_eq_rounded
                                      : Icons.mic_none_rounded,
                                  color: AppPalette.of(context).primary,
                                ),
                              )
                            : IconButton(
                                tooltip: 'Hapus teks',
                                onPressed: _clear,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.muted,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  SizedBox(
                    height: 56,
                    child: FilledButton(
                      onPressed: _draft.trim().isEmpty ? null : _runQuery,
                      child: const Text('Urai'),
                    ),
                  ),
                ],
              ),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.sm),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final item in suggestions)
                      ActionChip(
                        label: Text(item.word),
                        avatar: Icon(
                          Icons.menu_book_outlined,
                          size: 15,
                          color: AppPalette.of(context).primary,
                        ),
                        backgroundColor: AppPalette.of(context).surface,
                        side: BorderSide(color: AppPalette.of(context).border),
                        shape: const StadiumBorder(),
                        onPressed: () => _runQuery(item.word),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              if (plan.isEmpty) ...[
                const SectionHeader('Frasa cepat'),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final phrase in _quickPhrases)
                      ActionChip(
                        label: Text(phrase),
                        backgroundColor: AppPalette.of(context).primarySoft,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        labelStyle: TextStyle(
                          fontFamily: AppText.fontFamily,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppPalette.of(context).primary,
                        ),
                        onPressed: () => _runQuery(phrase),
                      ),
                  ],
                ),
              ] else ...[
                _PlanSummaryBar(plan: plan),
                const SizedBox(height: AppSpacing.md),
                _StepTimeline(
                  steps: plan.steps,
                  currentIndex: safeStep,
                  onSelect: _selectStep,
                ),
                const SizedBox(height: AppSpacing.md),
                _ActiveStepCard(
                  step: plan.steps[safeStep],
                  stepNumber: safeStep + 1,
                  totalSteps: plan.steps.length,
                  playing: _playing,
                  slowMode: _slowMode,
                  onPrev: safeStep > 0
                      ? () {
                          _stopAutoPlay();
                          _selectStep(safeStep - 1);
                        }
                      : null,
                  onNext: safeStep < plan.steps.length - 1
                      ? () {
                          _stopAutoPlay();
                          _selectStep(safeStep + 1);
                        }
                      : null,
                  onTogglePlay: plan.steps.length > 1
                      ? () => _togglePlay(plan.steps.length)
                      : null,
                  onToggleSpeed: plan.steps.length > 1
                      ? () => _toggleSpeed(plan.steps.length)
                      : null,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _PlanSummaryBar extends StatelessWidget {
  const _PlanSummaryBar({required this.plan});
  final TextToSignPlan plan;

  @override
  Widget build(BuildContext context) {
    final parts = <String>[
      '${plan.steps.length} langkah',
      if (plan.matchedWordCount > 0) '${plan.matchedWordCount} dari kamus',
      if (plan.spelledWordCount > 0) '${plan.spelledWordCount} dieja jari',
    ];
    return Row(
      children: [
        Expanded(
          child: Text(
            'URUTAN ISYARAT · ${parts.join(' · ').toUpperCase()}',
            style: AppText.overline,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _StepTimeline extends StatelessWidget {
  const _StepTimeline({
    required this.steps,
    required this.currentIndex,
    required this.onSelect,
  });

  final List<SignStep> steps;
  final int currentIndex;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: steps.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, index) {
          final step = steps[index];
          final active = index == currentIndex;
          return Material(
            color: active
                ? AppColors.primary
                : step.isFingerspelled
                ? p.accentSoft
                : p.surface,
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              onTap: () => onSelect(index),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: active
                        ? AppColors.primary
                        : step.isFingerspelled
                        ? AppColors.accent.withValues(alpha: 0.35)
                        : p.border,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${index + 1}.',
                      style: TextStyle(
                        fontFamily: AppText.fontFamily,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? Colors.white70 : p.muted,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      step.displayLabel,
                      style: TextStyle(
                        fontFamily: AppText.fontFamily,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: active
                            ? Colors.white
                            : step.isFingerspelled
                            ? p.accentInk
                            : p.ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ActiveStepCard extends StatelessWidget {
  const _ActiveStepCard({
    required this.step,
    required this.stepNumber,
    required this.totalSteps,
    required this.playing,
    required this.slowMode,
    required this.onPrev,
    required this.onNext,
    required this.onTogglePlay,
    required this.onToggleSpeed,
  });

  final SignStep step;
  final int stepNumber;
  final int totalSteps;
  final bool playing;
  final bool slowMode;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onTogglePlay;
  final VoidCallback? onToggleSpeed;

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final word = step.word;
    final isSingleLetter =
        step.displayLabel.length == 1 &&
        RegExp(r'^[A-Z]$').hasMatch(step.displayLabel);
    final isAdmin = authRepository.currentUser.isAdmin;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.xl,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.card),
              color: step.isFingerspelled ? p.accentSoft : p.primarySoft,
              border: Border.all(
                color: step.isFingerspelled
                    ? AppColors.accent.withValues(alpha: 0.30)
                    : p.primaryEdge,
              ),
            ),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TagPill(
                      step.isFingerspelled
                          ? 'EJAAN JARI (${step.letterIndex + 1}/${step.letterCount})'
                          : step.category.toUpperCase(),
                      background: step.isFingerspelled
                          ? AppColors.accent
                          : AppColors.primary,
                      foreground: Colors.white,
                    ),
                    Text(
                      'Langkah $stepNumber / $totalSteps',
                      style: AppText.label.copyWith(color: p.muted),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                if (step.hasImage) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      height: 170,
                      width: double.infinity,
                      child: SignImageView(
                        imageUrl: step.imageUrl,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                Text(
                  step.displayLabel,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    fontSize: step.hasImage
                        ? 24
                        : isSingleLetter
                        ? 56
                        : 32,
                    height: 1.15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: isSingleLetter ? 0 : -0.4,
                    color: step.isFingerspelled ? p.accentInk : p.primary,
                  ),
                ),
                if (step.isFingerspelled && step.sourceWord != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Mengeja kata "${step.sourceWord!.toUpperCase()}"',
                    style: AppText.label.copyWith(color: p.accentInk),
                  ),
                ],
              ],
            ),
          ),

          // Kontrol pemutar urutan
          if (totalSteps > 1) ...[
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                IconButton.outlined(
                  tooltip: 'Langkah sebelumnya',
                  onPressed: onPrev,
                  icon: const Icon(Icons.skip_previous_rounded),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onTogglePlay,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 44),
                    ),
                    icon: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    ),
                    label: Text(playing ? 'Jeda' : 'Putar urutan'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                IconButton.outlined(
                  tooltip: 'Langkah berikutnya',
                  onPressed: onNext,
                  icon: const Icon(Icons.skip_next_rounded),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onToggleSpeed,
                icon: const Icon(Icons.speed_rounded, size: 16),
                label: Text(
                  slowMode ? 'Kecepatan: Pelan' : 'Kecepatan: Normal',
                ),
              ),
            ),
          ],

          const Divider(height: AppSpacing.xl),

          // Panduan gerakan & arti
          if (step.howTo.isNotEmpty) ...[
            const Text('CARA MELAKUKAN GERAKAN', style: AppText.overline),
            const SizedBox(height: 6),
            Text(step.howTo, style: AppText.bodyStrong.copyWith(fontSize: 14.5)),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (step.meaning.isNotEmpty) ...[
            const Text('ARTI', style: AppText.overline),
            const SizedBox(height: 4),
            Text(
              step.meaning,
              style: AppText.body.copyWith(
                fontSize: 14,
                color: AppColors.muted,
              ),
            ),
          ],

          // Pintasan ke detail atau latihan kamera (khusus Admin)
          if (word != null || (isSingleLetter && isAdmin)) ...[
            const SizedBox(height: AppSpacing.lg),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                if (isSingleLetter && isAdmin)
                  OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => CameraScreen(
                          initialLetter: step.displayLabel,
                          startInTrainingMode: true,
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    icon: const Icon(Icons.photo_camera_outlined, size: 17),
                    label: Text('Latih huruf ${step.displayLabel}'),
                  ),
                if (word != null)
                  TextButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WordDetailScreen(word: word),
                      ),
                    ),
                    icon: const Icon(Icons.menu_book_outlined, size: 17),
                    label: const Text('Buka detail kamus'),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
