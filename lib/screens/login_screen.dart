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
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          children: [
            const Center(
              child: LogoBadge(
                size: 84,
                background: AppColors.primarySoft,
                foreground: AppColors.primary,
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text(
                'Masuk ke Gestura',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            const Center(
              child: Text(
                'Riwayat dan favorit akan tersimpan otomatis.',
                style: TextStyle(fontSize: 13, color: AppColors.muted),
              ),
            ),
            const SizedBox(height: 28),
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
              decoration: const InputDecoration(hintText: 'nama@email.com'),
            ),
            const SizedBox(height: 16),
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
                  tooltip: _obscure ? 'Tampilkan sandi' : 'Sembunyikan sandi',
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
            const SizedBox(height: 24),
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
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const RegisterScreen()),
              ),
              child: const Text('Belum punya akun? Daftar'),
            ),
            if (AppConfig.demoMode) ...[
              const SizedBox(height: 16),
              _DemoAdminHint(
                onFill: () => setState(() {
                  _email.text = AppConfig.demoAdminEmail;
                  _password.text = AppConfig.demoAdminPassword;
                  _error = null;
                }),
              ),
            ],
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Versi pengembangan: akun disimpan di perangkat ini saja.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Petunjuk akun admin contoh. Hanya tampil selama [AppConfig.demoMode] dan
/// dihapus bersama akunnya pada Langkah 4.
class _DemoAdminHint extends StatelessWidget {
  const _DemoAdminHint({required this.onFill});

  final VoidCallback onFill;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF6D6A8)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.admin_panel_settings_outlined,
                size: 16,
                color: Color(0xFFB4741C),
              ),
              const SizedBox(width: 6),
              const Text(
                'Akun admin demo',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF7A4E10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            '${AppConfig.demoAdminEmail} · ${AppConfig.demoAdminPassword}',
            style: TextStyle(fontSize: 12, color: Color(0xFF7A4E10)),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onFill,
              icon: const Icon(Icons.content_paste_rounded, size: 15),
              label: const Text('Isi otomatis'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFB4741C),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
