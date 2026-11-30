
import 'package:flutter/material.dart';

import '../auth/auth_service.dart';
import '../theme/app_theme_controller.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final AuthService _authService = AuthService();

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  static const Color primaryGreen = Color(0xFF008F46);
  static const Color darkGreen = Color(0xFF00C853);
  static const Color lightGreen = Color(0xFF008F46);

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      await _authService.register(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Account created successfully! Please log in.',
          ),
          backgroundColor: Color(0xFF16803C),
          duration: Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      final message =
          e.toString().replaceFirst('Exception: ', '');

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red.shade700,
          duration: const Duration(seconds: 5),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _themeToggle(bool isDark) {
    return Align(
      alignment: Alignment.centerRight,
      child: OutlinedButton.icon(
        onPressed: AppThemeController.toggleTheme,
        icon: Icon(
          isDark ? Icons.light_mode : Icons.dark_mode,
          size: 18,
        ),
        label: Text(isDark ? 'Light Mode' : 'Dark Mode'),
        style: OutlinedButton.styleFrom(
          foregroundColor: isDark
              ? const Color(0xFF69F0AE)
              : const Color(0xFF263238),
          side: BorderSide(
            color: isDark
                ? const Color(0xFF405348)
                : const Color(0xFFD5DEE8),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    required bool isDark,
    Widget? suffix,
  }) {
    final mutedColor =
        isDark ? const Color(0xFF9AA69D) : const Color(0xFF64748B);

    final borderColor =
        isDark ? const Color(0xFF29382E) : const Color(0xFFD8E1EB);

    final fillColor =
        isDark ? const Color(0xFF1A241D) : const Color(0xFFF1F5F9);

    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: mutedColor),
      prefixIcon: Icon(
        icon,
        color: isDark ? const Color(0xFF69F0AE) : lightGreen,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 19,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(
          color: primaryGreen,
          width: 1.5,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }

  Widget _buildNameField(bool isDark) {
    return TextFormField(
      controller: _nameController,
      keyboardType: TextInputType.name,
      textInputAction: TextInputAction.next,
      style: _inputTextStyle(isDark),
      decoration: _inputDecoration(
        label: 'Full Name',
        icon: Icons.person_outline,
        isDark: isDark,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter your name';
        }

        if (value.trim().length < 2) {
          return 'Name must contain at least 2 characters';
        }

        return null;
      },
    );
  }

  Widget _buildEmailField(bool isDark) {
    return TextFormField(
      controller: _emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      style: _inputTextStyle(isDark),
      decoration: _inputDecoration(
        label: 'Email Address',
        icon: Icons.alternate_email,
        isDark: isDark,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return 'Please enter your email';
        }

        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
            .hasMatch(value.trim())) {
          return 'Enter a valid email address';
        }

        return null;
      },
    );
  }

  Widget _buildPasswordField(bool isDark) {
    final mutedColor =
        isDark ? const Color(0xFF9AA69D) : const Color(0xFF64748B);

    return TextFormField(
      controller: _passwordController,
      obscureText: _obscurePassword,
      textInputAction: TextInputAction.next,
      style: _inputTextStyle(isDark),
      decoration: _inputDecoration(
        label: 'Password',
        icon: Icons.lock_outline,
        isDark: isDark,
        suffix: IconButton(
          onPressed: () {
            setState(() {
              _obscurePassword = !_obscurePassword;
            });
          },
          icon: Icon(
            _obscurePassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: mutedColor,
          ),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please enter a password';
        }

        if (value.length < 6) {
          return 'Password must be at least 6 characters';
        }

        return null;
      },
    );
  }

  Widget _buildConfirmPasswordField(bool isDark) {
    final mutedColor =
        isDark ? const Color(0xFF9AA69D) : const Color(0xFF64748B);

    return TextFormField(
      controller: _confirmPasswordController,
      obscureText: _obscureConfirmPassword,
      textInputAction: TextInputAction.done,
      style: _inputTextStyle(isDark),
      onFieldSubmitted: (_) {
        if (!_isLoading) _register();
      },
      decoration: _inputDecoration(
        label: 'Confirm Password',
        icon: Icons.lock_reset,
        isDark: isDark,
        suffix: IconButton(
          onPressed: () {
            setState(() {
              _obscureConfirmPassword =
                  !_obscureConfirmPassword;
            });
          },
          icon: Icon(
            _obscureConfirmPassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: mutedColor,
          ),
        ),
      ),
      validator: (value) {
        if (value == null || value.isEmpty) {
          return 'Please confirm your password';
        }

        if (value != _passwordController.text) {
          return 'Passwords do not match';
        }

        return null;
      },
    );
  }

  TextStyle _inputTextStyle(bool isDark) {
    return TextStyle(
      color: isDark ? Colors.white : const Color(0xFF263238),
    );
  }

  Widget _fieldLabel(String label, Color color) {
    return Text(
      label,
      style: TextStyle(
        color: color,
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildHeader(bool isDark) {
    final titleColor =
        isDark ? Colors.white : const Color(0xFF17231D);

    final mutedColor =
        isDark ? const Color(0xFF9AA69D) : const Color(0xFF64748B);

    final accent =
        isDark ? const Color(0xFF69F0AE) : lightGreen;

    return Column(
      children: [
        Container(
          height: 82,
          width: 82,
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF12251A)
                : const Color(0xFFE5F5EC),
            borderRadius: BorderRadius.circular(25),
            border: Border.all(
              color: accent.withValues(alpha: 0.5),
              width: 1.3,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.13),
                blurRadius: 25,
                spreadRadius: 2,
              ),
            ],
          ),
          child: Icon(
            Icons.person_add_alt_1,
            color: accent,
            size: 42,
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'CREATE ACCOUNT',
          style: TextStyle(
            color: titleColor,
            fontSize: 25,
            fontWeight: FontWeight.w800,
            letterSpacing: 2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Start managing your business smarter.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: mutedColor,
            fontSize: 14,
          ),
        ),
      ],
    );
  }

  Widget _buildRegisterButton(bool isDark) {
    return SizedBox(
      height: 55,
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _register,
        style: ElevatedButton.styleFrom(
          backgroundColor: isDark ? darkGreen : lightGreen,
          foregroundColor: Colors.white,
          disabledBackgroundColor:
              (isDark ? darkGreen : lightGreen)
                  .withValues(alpha: 0.5),
          elevation: 5,
          shadowColor: (isDark ? darkGreen : lightGreen)
              .withValues(alpha: 0.25),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 23,
                width: 23,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Create Account',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 10),
                  Icon(Icons.arrow_forward_rounded),
                ],
              ),
      ),
    );
  }

  Widget _dividerLabel(
    String label,
    bool isDark,
    Color mutedColor,
  ) {
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.15)
        : const Color(0xFFD8E1EB);

    return Row(
      children: [
        Expanded(child: Divider(color: dividerColor)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            label,
            style: TextStyle(
              color: mutedColor,
              fontSize: 11,
              letterSpacing: 1,
            ),
          ),
        ),
        Expanded(child: Divider(color: dividerColor)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (context, mode, child) {
        final isDark = mode == ThemeMode.dark;

        final background = isDark
            ? const Color(0xFF080C09)
            : const Color(0xFFF5F7FB);

        final card = isDark
            ? const Color(0xFF121A15)
            : Colors.white;

        final titleColor =
            isDark ? Colors.white : const Color(0xFF17231D);

        final mutedColor =
            isDark ? const Color(0xFF9AA69D) : const Color(0xFF64748B);

        final accent =
            isDark ? const Color(0xFF69F0AE) : lightGreen;

        return Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: background,
            foregroundColor: titleColor,
            elevation: 0,
            centerTitle: true,
            title: Text(
              'Create Account',
              style: TextStyle(
                color: titleColor,
                fontWeight: FontWeight.bold,
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: IconButton(
                  tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                  onPressed: AppThemeController.toggleTheme,
                  icon: Icon(
                    isDark ? Icons.light_mode : Icons.dark_mode,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 25,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),
                  child: Column(
                    children: [
                      _themeToggle(isDark),
                      const SizedBox(height: 20),
                      _buildHeader(isDark),
                      const SizedBox(height: 35),
                      Container(
                        padding: const EdgeInsets.all(23),
                        decoration: BoxDecoration(
                          color: card,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark
                                ? const Color(0xFF26372C)
                                : const Color(0xFFDCE4EC),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.25 : 0.07,
                              ),
                              blurRadius: 25,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                'Create Your CRM Account',
                                style: TextStyle(
                                  color: titleColor,
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Enter your details to get started.',
                                style: TextStyle(
                                  color: mutedColor,
                                  fontSize: 14,
                                ),
                              ),
                              const SizedBox(height: 28),
                              _fieldLabel('FULL NAME', accent),
                              const SizedBox(height: 9),
                              _buildNameField(isDark),
                              const SizedBox(height: 20),
                              _fieldLabel('EMAIL ADDRESS', accent),
                              const SizedBox(height: 9),
                              _buildEmailField(isDark),
                              const SizedBox(height: 20),
                              _fieldLabel('PASSWORD', accent),
                              const SizedBox(height: 9),
                              _buildPasswordField(isDark),
                              const SizedBox(height: 20),
                              _fieldLabel('CONFIRM PASSWORD', accent),
                              const SizedBox(height: 9),
                              _buildConfirmPasswordField(isDark),
                              const SizedBox(height: 28),
                              _buildRegisterButton(isDark),
                              const SizedBox(height: 23),
                              _dividerLabel(
                                'ALREADY REGISTERED?',
                                isDark,
                                mutedColor,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Text(
                                      'Already have an account?',
                                      style: TextStyle(
                                        color: mutedColor,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: _isLoading
                                        ? null
                                        : () {
                                            Navigator.pushReplacement(
                                              context,
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    const LoginScreen(),
                                              ),
                                            );
                                          },
                                    child: Text(
                                      'Login',
                                      style: TextStyle(
                                        color: accent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.shield_outlined,
                            color: accent,
                            size: 16,
                          ),
                          const SizedBox(width: 7),
                          Text(
                            'Secure access to your business workspace',
                            style: TextStyle(
                              color: mutedColor,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
