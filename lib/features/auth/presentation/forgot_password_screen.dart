import 'package:flutter/material.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  final _email = TextEditingController();
  final _oldPassword = TextEditingController();
  final _newPassword = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _loading = false;
  String? _error;

  bool get _emailIsValid => _emailPattern.hasMatch(_email.text.trim());
  bool get _newPasswordIsValid => _newPassword.text.length >= 8;

  @override
  void dispose() {
    _email.dispose();
    _oldPassword.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
    });

    if (!_emailIsValid) {
      setState(() => _error = 'Masukkan email akun yang terdaftar.');
      return;
    }
    if (_oldPassword.text.isEmpty) {
      setState(() => _error = 'Kata sandi lama wajib diisi.');
      return;
    }
    if (!_newPasswordIsValid) {
      setState(() => _error = 'Kata sandi baru minimal 8 karakter.');
      return;
    }
    if (_oldPassword.text == _newPassword.text) {
      setState(
        () => _error = 'Kata sandi baru harus berbeda dari kata sandi lama.',
      );
      return;
    }

    setState(() => _loading = true);
    final email = _email.text.trim();

    try {
      final signedIn = await SupabaseService.instance.signIn(
        email: email,
        password: _oldPassword.text,
      );
      if (signedIn.user == null) {
        throw Exception('Kata sandi lama salah.');
      }

      await SupabaseService.instance.updatePassword(_newPassword.text);
      await SupabaseService.instance.signOut();
      if (!mounted) return;

      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const _PasswordUpdatedDialog(),
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      final message = e.toString().replaceFirst(
        RegExp(r'^Exception:\s*'),
        '',
      );
      setState(() {
        _error = message.toLowerCase().contains('invalid login')
            ? 'Email atau kata sandi lama salah.'
            : message;
      });
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
        ),
        title: const Text(
          'Ubah Kata Sandi',
          style: TextStyle(
            color: AppColors.onSurface,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            '3DMARKET 3D VAULT • PEMULIHAN AKUN',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.tertiary,
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Ganti Kata Sandi',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text(
            'Masukkan email, kata sandi lama, lalu kata sandi baru. Sandi baru langsung tersimpan di akun.',
            style: TextStyle(color: AppColors.onSurfaceVariant, height: 1.4),
          ),
          const SizedBox(height: 18),
          if (_error != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.errorContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                _error!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onErrorContainer,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          _field(
            'Email Akun',
            _email,
            'nama@domain.com',
            Icons.mail_outline,
          ),
          const SizedBox(height: 14),
          _field(
            'Kata Sandi Lama',
            _oldPassword,
            'Sandi yang dipakai sekarang',
            Icons.lock_outline,
            obscure: _obscureOld,
            trailing: IconButton(
              onPressed: () => setState(() => _obscureOld = !_obscureOld),
              icon: Icon(
                _obscureOld ? Icons.visibility : Icons.visibility_off,
                color: AppColors.secondary,
              ),
            ),
          ),
          const SizedBox(height: 14),
          _field(
            'Kata Sandi Baru',
            _newPassword,
            'Minimal 8 karakter',
            Icons.lock_reset,
            obscure: _obscureNew,
            trailing: IconButton(
              onPressed: () => setState(() => _obscureNew = !_obscureNew),
              icon: Icon(
                _obscureNew ? Icons.visibility : Icons.visibility_off,
                color: AppColors.secondary,
              ),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _loading ? null : _submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: _loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save),
              label: const Text(
                'Simpan Kata Sandi Baru',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    String hint,
    IconData icon, {
    bool obscure = false,
    Widget? trailing,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          obscureText: obscure,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: AppColors.secondary),
            suffixIcon: trailing,
            filled: true,
            fillColor: Colors.white,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
      ],
    );
  }
}

class _PasswordUpdatedDialog extends StatefulWidget {
  const _PasswordUpdatedDialog();

  @override
  State<_PasswordUpdatedDialog> createState() => _PasswordUpdatedDialogState();
}

class _PasswordUpdatedDialogState extends State<_PasswordUpdatedDialog> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.check_circle, color: Color(0xFF2E7D32), size: 48),
          SizedBox(height: 12),
          Text(
            'Kata sandi berhasil diubah',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 6),
          Text(
            'Sandi baru sudah tersimpan. Silakan masuk kembali.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

