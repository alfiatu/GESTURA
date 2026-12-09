import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/speech/device_speech_service.dart';
import '../theme.dart';
import 'two_way_chat_screen.dart';

/// Tampilan teks besar berkontras tinggi untuk ditunjukkan langsung ke lawan
/// bicara, dilengkapi tombol baca suara dan balas 2 arah.
class FullscreenDisplayScreen extends StatelessWidget {
  const FullscreenDisplayScreen({
    super.key,
    required this.text,
    this.subtitle,
  });

  final String text;
  final String? subtitle;

  Future<void> _copy(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(content: Text('Teks disalin ke papan klip.')));
  }

  Future<void> _speak(BuildContext context) async {
    try {
      final ok = await DeviceSpeechService.speak(text);
      if (!ok && context.mounted && !DeviceSpeechService.isSupported) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Pemutar suara tersedia di perangkat Android.'),
            ),
          );
      }
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('Suara baca belum tersedia: $error')),
        );
    }
  }

  void _replyTwoWay(BuildContext context) {
    unawaited(DeviceSpeechService.stopSpeaking());
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => TwoWayChatScreen(initialSignedText: text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cameraBg,
      appBar: AppBar(
        backgroundColor: AppColors.cameraBg,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: const Text('Tampilkan ke Lawan Bicara'),
        titleTextStyle: const TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        actions: [
          IconButton(
            tooltip: 'Salin teks',
            onPressed: () => _copy(context),
            icon: const Icon(Icons.copy_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          child: Column(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.maybePop(context),
                  child: Center(
                    child: SingleChildScrollView(
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: AppText.fontFamily,
                          color: Colors.white,
                          fontSize: 44,
                          height: 1.2,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  subtitle!,
                  textAlign: TextAlign.center,
                  style: AppText.onDark.copyWith(color: Colors.white70),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _speak(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: AppColors.cameraBorder),
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(Icons.volume_up_rounded, size: 19),
                      label: const Text('Bacakan'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _replyTwoWay(context),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primaryOnDark,
                        foregroundColor: AppColors.cameraBg,
                        minimumSize: const Size(0, 48),
                      ),
                      icon: const Icon(Icons.reply_rounded, size: 19),
                      label: const Text('Balas 2 Arah'),
                    ),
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
