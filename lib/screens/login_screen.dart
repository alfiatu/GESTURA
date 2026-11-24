import 'package:flutter/material.dart';

import '../core/app_config.dart';
import '../core/auth/auth_repository.dart';
import '../core/auth/auth_service.dart';
import '../theme.dart';
import '../widgets.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await authRepository.signIn(
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;
      navigator.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Berhasil masuk.')));
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Masuk')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.sm,
            AppSpacing.screen,
            AppSpacing.xxl,
          ),
          children: [
            const SizedBox(height: AppSpacing.sm),
            const Center(child: LogoBadge(size: 72)),
            const SizedBox(height: AppSpacing.lg),
            Center(
              child: Text(
                'Masuk ke Gestura',
                style: AppText.title.copyWith(fontSize: 20),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Center(
              child: Text(
                'Riwayat dan favorit akan tersimpan otomatis.',
                textAlign: TextAlign.center,
                style: AppText.caption,
              ),
            ),
            const SizedBox(height: AppSpacing.xxl),
            AppCard(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FieldLabel('Email'),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    validator: (v) {
                      final value = v?.trim() ?? '';
                      if (value.isEmpty) return 'Email wajib diisi';
                      if (!value.contains('@')) return 'Format email tidak valid';
                      return null;
                    },
                    decoration: const InputDecoration(
                      hintText: 'nama@email.com',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const FieldLabel('Kata sandi'),
                  TextFormField(
                    controller: _password,
                    obscureText: _obscure,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.password],
                    onFieldSubmitted: (_) => _submit(),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'Kata sandi wajib diisi' : null,
                    decoration: InputDecoration(
                      hintText: 'Kata sandi',
                      errorText: _error,
                      suffixIcon: IconButton(
                        tooltip: _obscure
                            ? 'Tampilkan sandi'
                            : 'Sembunyikan sandi',
                        icon: Icon(
                          _obscure
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: AppColors.muted,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  ElevatedButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Masuk'),
                  ),
                ],
              ),
            ),
            TextButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const RegisterScreen()),
              ),
              child: const Text('Belum punya akun? Daftar'),
            ),
            if (AppConfig.demoMode) ...[
              const SizedBox(height: AppSpacing.xs),
              InfoBanner(
                tone: InfoTone.warning,
                icon: Icons.admin_panel_settings_outlined,
                title: 'Akun admin demo',
                message:
                    '${AppConfig.demoAdminEmail} · ${AppConfig.demoAdminPassword}',
                action: TextButton.icon(
                  onPressed: () => setState(() {
                    _email.text = AppConfig.demoAdminEmail;
                    _password.text = AppConfig.demoAdminPassword;
                    _error = null;
                  }),
                  icon: const Icon(Icons.content_paste_rounded, size: 15),
                  label: const Text('Isi otomatis'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.accentInk,
                    minimumSize: const Size(0, 32),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontFamily: AppText.fontFamily,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            const Center(
              child: Text(
                'Versi pengembangan: akun disimpan di perangkat ini saja.',
                textAlign: TextAlign.center,
                style: AppText.caption,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
