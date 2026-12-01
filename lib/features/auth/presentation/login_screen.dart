import 'package:go_router/go_router.dart';
import 'package:flutter/material.dart';
import 'package:_3dmarket/core/constants/app_colors.dart';
import 'package:_3dmarket/app/router.dart';
import 'package:_3dmarket/features/auth/domain/auth_session.dart';
import 'package:_3dmarket/services/supabase_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final RegExp _emailPattern = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _obscure = true;
  bool _remember = true;
  bool _loading = false;

  bool _emailTouched = false;
  bool _passwordTouched = false;
  String? _authError;

  bool get _busy => _loading;

  bool get _emailIsValid => _emailPattern.hasMatch(_email.text.trim());
  bool get _passwordIsValid => _password.text.length >= 8;
  bool get _formIsValid => _emailIsValid && _passwordIsValid;

  String? get _emailError {
    if (!_emailTouched) return null;
    final value = _email.text.trim();
    if (value.isEmpty) return 'Email wajib diisi';
    if (!_emailPattern.hasMatch(value)) {
      return 'Format email belum valid (contoh: nama@domain.com)';
    }
    return null;
  }

  String? get _passwordError {
    if (!_passwordTouched) return null;
    if (_password.text.isEmpty) return 'Kata sandi wajib diisi';
    if (_password.text.length < 8) return 'Minimal 8 karakter';
    return null;
  }

  @override
  void initState() {
    super.initState();
    _email.addListener(() => _onInputChanged(email: true));
    _password.addListener(() => _onInputChanged(email: false));
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onInputChanged({required bool email}) {
    if (!mounted) return;
    setState(() {
      if (email) {
        _emailTouched = true;
      } else {
        _passwordTouched = true;
      }
      if (_authError != null) _authError = null;
    });
  }

  Future<void> _submit() async {
    setState(() {
      _emailTouched = true;
      _passwordTouched = true;
      _authError = null;
    });

    if (!_formIsValid) {
      setState(() {
        _authError = 'Periksa kembali email dan kata sandi Anda.';
      });
      return;
    }

    setState(() {
      _loading = true;
    });

    final email = _email.text.trim();
    final password = _password.text;

    try {
      final res = await SupabaseService.instance.signIn(
        email: email,
        password: password,
      );
      if (!mounted) return;

      if (res.user != null) {
        final profile = await SupabaseService.instance.getProfile();
        final role = profile?['role']?.toString().toLowerCase() ?? 'buyer';

        // Blokir akun oleh admin → tolak login dengan pesan eksplisit.
        if ((profile?['blocked'] as bool?) == true) {
          setState(() {
            _loading = false;
          });
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Akun Anda telah diblokir oleh admin.'),
              backgroundColor: Colors.redAccent,
            ),
          );
          return;
        }

        setState(() {
          _loading = false;
        });

        AuthSession.instance.syncFromSupabase(email: email, roleStr: role);
        await _showLoginSuccess();
        if (!mounted) return;

        if (role == 'admin') {
          context.go(AppRouter.admin);
        } else {
          context.go(AppRouter.main);
        }
      }
    } catch (_) {
      if (!mounted) return;

      var emailRegistered = false;
      try {
        emailRegistered = await SupabaseService.instance.emailExists(email);
      } catch (_) {
        // Keep generic auth error when profile lookup is unavailable.
      }

      setState(() {
        _loading = false;
        _authError = emailRegistered
            ? 'Kata sandi salah. Periksa kembali kata sandi Anda.'
            : 'Email belum terdaftar. Silakan daftar terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _loading = false;
      _authError = 'Email atau kata sandi tidak cocok.';
    });
  }

  Future<void> _showLoginSuccess() {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _LoginSuccessDialog(email: _email.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface.withValues(alpha: 0.92),
        elevation: 0,
        leading: IconButton(
          onPressed: () => context.go(AppRouter.onboarding),
          icon: const Icon(Icons.arrow_back, color: AppColors.onSurface),
        ),
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '3DMARKET STUDIO',
              style: TextStyle(
                fontSize: 10,
                letterSpacing: 1.4,
                color: AppColors.tertiary,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              'Autentikasi Vault',
              style: TextStyle(
                fontSize: 14,
                color: AppColors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              '3DMARKET 3D VAULT • AKUN KREATOR',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: AppColors.tertiary,
                letterSpacing: 1,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Masuk ke Studio 3DMARKET',
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: AppColors.onSurface,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Pusat kurasi aset 3D Blender resolusi tinggi, shader nodular, dan lisensi komersial eksklusif.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.onSurfaceVariant,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 16),
          _spotlight(),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.surfaceContainerHigh),
            ),
            child: Column(
              children: [
                if (_authError != null) ...[
                  _inlineError(_authError!),
                  const SizedBox(height: 14),
                ],
                _field(
                  'Alamat Email atau ID Kreator',
                  _email,
                  Icons.alternate_email,
                  'nama@domain.com',
                  errorText: _emailError,
                  keyboardType: TextInputType.emailAddress,
                  onSubmitted: (_) => _submit(),
                  trailing: _emailTouched && _emailIsValid
                      ? const Padding(
                          padding: EdgeInsets.only(right: 12),
                          child: Icon(
                            Icons.check_circle,
                            color: Color(0xFF2E7D32),
                            size: 20,
                          ),
                        )
                      : null,
                ),
                const SizedBox(height: 14),
                _field(
                  'Kata Sandi',
                  _password,
                  Icons.lock_open,
                  'Minimal 8 karakter terenkripsi',
                  obscure: _obscure,
                  errorText: _passwordError,
                  onSubmitted: (_) => _submit(),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_passwordTouched && _passwordIsValid)
                        const Icon(
                          Icons.check_circle,
                          color: Color(0xFF2E7D32),
                          size: 19,
                        ),
                      IconButton(
                        onPressed: () => setState(() => _obscure = !_obscure),
                        tooltip: _obscure
                            ? 'Tampilkan kata sandi'
                            : 'Sembunyikan kata sandi',
                        icon: Icon(
                          _obscure ? Icons.visibility : Icons.visibility_off,
                          color: AppColors.secondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_passwordTouched || _password.text.isNotEmpty)
                  _passwordRule(),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Checkbox(
                      value: _remember,
                      activeColor: AppColors.primary,
                      onChanged: (v) => setState(() => _remember = v ?? false),
                    ),
                    const Expanded(
                      child: Text(
                        'Ingat saya di perangkat ini',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.push(AppRouter.forgot),
                      child: const Text('Lupa sandi?'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : _submit,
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
                        : const Icon(Icons.login),
                    label: const Text(
                      'Masuk',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Belum memiliki lisensi kreator? ',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
              TextButton(
                onPressed: () => context.push(AppRouter.register),
                child: const Text('Daftar Akun Baru'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: const [
              _Trust('verified', 'Lisensi Komersial', 'Terverifikasi'),
              SizedBox(width: 8),
              _Trust('grid_4x4', '100% Quads', 'Clean Topology'),
              SizedBox(width: 8),
              _Trust('lock', 'Enkripsi Aman', 'Firebase Auth'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _inlineError(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline,
            size: 16,
            color: AppColors.onErrorContainer,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: AppColors.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _passwordRule() {
    final valid = _passwordIsValid;
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 2),
      child: Row(
        children: [
          Icon(
            valid ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 13,
            color: valid ? const Color(0xFF2E7D32) : AppColors.outline,
          ),
          const SizedBox(width: 4),
          Text(
            'Minimal 8 karakter',
            style: TextStyle(
              fontSize: 10.5,
              color: valid ? const Color(0xFF2E7D32) : AppColors.outline,
            ),
          ),
        ],
      ),
    );
  }

  Widget _spotlight() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.surfaceContainerHigh),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.network(
              'https://lh3.googleusercontent.com/aida-public/AB6AXuDmbquykuwPPFtfWAgvnJF0m44UyYuk3cRsUcM4wdg1Dklm41d18UhTstqmJbrF5JSo6xoIRKy90IM_-dy_KzmvsBEHXnBWRkqbGeDd5LvuiV-pUe7cE2RLV6s-lE182wsbtKrGiABEeMOlvZE5SiiWDHDCSvxXx7MYYAOg8wo7ttjkb06AL-OL7nSD-2SogPu0H4r7nfkkCZ1Sk0GDCk6iKTUAG1ibtSuFkCEB3jE',
              width: 58,
              height: 58,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'SPOTLIGHT MINGGUAN',
                  style: TextStyle(
                    fontSize: 10,
                    color: AppColors.primary,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  'Cybernetic Mechanoid Hand v4.2',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  'Blender 4.x • 4K PBR Textures',
                  style: TextStyle(fontSize: 11, color: AppColors.secondary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(
    String label,
    TextEditingController controller,
    IconData icon,
    String hint, {
    bool obscure = false,
    Widget? trailing,
    String? errorText,
    TextInputType? keyboardType,
    ValueChanged<String>? onSubmitted,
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
          keyboardType: keyboardType,
          textInputAction: TextInputAction.next,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: hint,
            errorText: errorText,
            errorMaxLines: 2,
            prefixIcon: Icon(icon, color: AppColors.secondary),
            suffixIcon: trailing,
            filled: true,
            fillColor: AppColors.surfaceContainerLow,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: errorText == null
                    ? AppColors.surfaceContainerHigh
                    : AppColors.error,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(
                color: errorText == null ? AppColors.primary : AppColors.error,
                width: 1.4,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LoginSuccessDialog extends StatefulWidget {
  const _LoginSuccessDialog({required this.email});

  final String email;

  @override
  State<_LoginSuccessDialog> createState() => _LoginSuccessDialogState();
}

class _LoginSuccessDialogState extends State<_LoginSuccessDialog> {
  bool _showSuccess = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showSuccess = true);
    });
    Future<void>.delayed(const Duration(milliseconds: 1750), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _showSuccess
                ? const Icon(
                    Icons.check_circle,
                    key: ValueKey('success'),
                    color: Color(0xFF2E7D32),
                    size: 48,
                  )
                : const SizedBox(
                    key: ValueKey('loading'),
                    width: 42,
                    height: 42,
                    child: CircularProgressIndicator(
                      strokeWidth: 3,
                      color: AppColors.primary,
                    ),
                  ),
          ),
          const SizedBox(height: 16),
          Text(
            _showSuccess ? 'Login berhasil' : 'Memverifikasi akun...',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          if (_showSuccess) ...[
            const SizedBox(height: 6),
            Text('Akun ${widget.email} berhasil masuk.'),
          ],
        ],
      ),
    );
  }
}

class _Trust extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  const _Trust(this.icon, this.title, this.subtitle);

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.surfaceContainerHigh),
        ),
        child: Column(
          children: [
            const Icon(Icons.verified, color: AppColors.tertiary, size: 18),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
            ),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 9, color: AppColors.secondary),
            ),
          ],
        ),
      ),
    );
  }
}
