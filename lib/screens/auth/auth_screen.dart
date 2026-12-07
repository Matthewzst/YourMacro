import 'package:flutter/material.dart';
import 'package:your_macro/api/api_client.dart';
import 'package:your_macro/config/api_config.dart';
import 'package:your_macro/models/macro_models.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/theme/app_theme.dart';
import 'package:your_macro/widgets/auth_widgets.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLoginView = true;

  void _toggleView() {
    setState(() {
      _isLoginView = !_isLoginView;
    });
  }

  Future<void> _showApiUrlDialog() async {
    final session = SessionScope.read(context);
    final controller = TextEditingController(text: session.baseUrl);
    final p = AppPalette.of(context);

    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adres serwera API'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Domyślnie: http://10.0.2.2:5000 (emulator Android) lub http://localhost:5000 (Web / Windows).',
              style: TextStyle(fontSize: 12, color: p.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              decoration: const InputDecoration(
                labelText: 'Base URL',
                hintText: 'http://localhost:5000',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await session.setBaseUrl(ApiConfig.defaultBaseUrl);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Domyślny'),
          ),
          ElevatedButton(
            onPressed: () async {
              await session.setBaseUrl(controller.text);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Zapisz'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final p = AppPalette.of(context);

    return Scaffold(
      backgroundColor: p.authBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: session.isDarkMode
                ? 'Przełącz na jasny motyw'
                : 'Przełącz na ciemny motyw',
            onPressed: () => session.toggleTheme(),
            icon: Icon(
              session.isDarkMode
                  ? Icons.light_mode_outlined
                  : Icons.dark_mode_outlined,
              size: 20,
              color: p.textSecondary,
            ),
          ),
          TextButton.icon(
            onPressed: _showApiUrlDialog,
            icon: Icon(Icons.dns_outlined, size: 17, color: p.textSecondary),
            label: Text(
              session.baseUrl.replaceFirst(RegExp(r'^https?://'), ''),
              style: TextStyle(color: p.textSecondary, fontSize: 12),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _isLoginView
                    ? _LoginForm(
                        key: const ValueKey('LoginForm'),
                        onSwitchToRegister: _toggleView,
                      )
                    : _RegisterForm(
                        key: const ValueKey('RegisterForm'),
                        onSwitchToLogin: _toggleView,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  final VoidCallback onSwitchToRegister;

  const _LoginForm({super.key, required this.onSwitchToRegister});

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    if (email.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wpisz adres e-mail i hasło.')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await SessionScope.read(context).login(email, password);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Błąd logowania: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const AuthHeader(title: 'Zaloguj się'),
        const SizedBox(height: 56),
        CustomTextField(
          label: 'Email',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          hintText: 'twoj@email.pl',
        ),
        const SizedBox(height: 16),
        PasswordTextField(
          label: 'Hasło',
          controller: _passwordController,
          obscureText: _obscurePassword,
          onToggleVisibility: () {
            setState(() => _obscurePassword = !_obscurePassword);
          },
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleLogin,
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Zaloguj'),
          ),
        ),
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Funkcja resetowania hasła będzie dostępna wkrótce.'),
                ),
              );
            },
            child: Text(
              'Nie pamiętam hasła',
              style: TextStyle(
                color: p.textSecondary,
                fontSize: 12,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: SocialAuthButton(
                icon: Icons.g_mobiledata_rounded,
                label: 'Google',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Logowanie Google będzie dostępne wkrótce.'),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SocialAuthButton(
                icon: Icons.facebook_rounded,
                label: 'Facebook',
                onTap: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Logowanie Facebook będzie dostępne wkrótce.'),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 22),
        Center(
          child: TextButton(
            onPressed: widget.onSwitchToRegister,
            child: Text.rich(
              TextSpan(
                text: 'Nie masz konta? ',
                style: TextStyle(color: p.textSecondary, fontSize: 14),
                children: const [
                  TextSpan(
                    text: 'Zarejestruj się',
                    style: TextStyle(
                      color: AppColors.primeAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _RegisterForm extends StatefulWidget {
  final VoidCallback onSwitchToLogin;

  const _RegisterForm({super.key, required this.onSwitchToLogin});

  @override
  State<_RegisterForm> createState() => _RegisterFormState();
}

class _RegisterFormState extends State<_RegisterForm> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _repeatPasswordController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  String _gender = 'male';
  String _activityLevel = 'moderate';
  String _goalType = 'maintain';
  bool _showBodyDetails = false;
  bool _obscurePasswords = true;
  bool _isLoading = false;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _repeatPasswordController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  Future<void> _handleRegister() async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final repeatPassword = _repeatPasswordController.text;

    if (firstName.isEmpty ||
        email.isEmpty ||
        password.isEmpty ||
        repeatPassword.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wypełnij imię, e-mail oraz hasło.')),
      );
      return;
    }

    if (!email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Podaj prawidłowy adres e-mail.')),
      );
      return;
    }

    if (password.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hasło musi mieć co najmniej 6 znaków.')),
      );
      return;
    }

    if (password != repeatPassword) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hasła nie są takie same.')),
      );
      return;
    }

    final height = double.tryParse(_heightController.text.replaceAll(',', '.'));
    final weight = double.tryParse(_weightController.text.replaceAll(',', '.'));

    setState(() => _isLoading = true);
    try {
      await SessionScope.read(context).register(
        firstName: firstName,
        lastName: lastName,
        email: email,
        password: password,
        gender: _showBodyDetails ? _gender : null,
        heightCm: _showBodyDetails ? height : null,
        weightKg: _showBodyDetails ? weight : null,
        activityLevel: _activityLevel,
        goalType: _goalType,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Błąd rejestracji: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const AuthHeader(title: 'Zarejestruj się'),
        const SizedBox(height: 36),
        Row(
          children: [
            Expanded(
              child: CustomTextField(
                label: 'Imię',
                controller: _firstNameController,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: CustomTextField(
                label: 'Nazwisko',
                controller: _lastNameController,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        CustomTextField(
          label: 'Email',
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 14),
        PasswordTextField(
          label: 'Hasło',
          controller: _passwordController,
          obscureText: _obscurePasswords,
          onToggleVisibility: () {
            setState(() => _obscurePasswords = !_obscurePasswords);
          },
        ),
        const SizedBox(height: 14),
        PasswordTextField(
          label: 'Powtórz hasło',
          controller: _repeatPasswordController,
          obscureText: _obscurePasswords,
          onToggleVisibility: () {
            setState(() => _obscurePasswords = !_obscurePasswords);
          },
        ),
        const SizedBox(height: 12),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _showBodyDetails = !_showBodyDetails),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  _showBodyDetails ? Icons.expand_less : Icons.expand_more,
                  color: AppColors.primeAccent,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Parametry sylwetki i cel (opcjonalnie)',
                    style: TextStyle(
                      color: p.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_showBodyDetails) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _gender,
                  decoration: const InputDecoration(labelText: 'Płeć'),
                  items: EnumLabels.genders.entries
                      .map(
                        (e) =>
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _gender = val);
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _heightController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Wzrost (cm)'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _weightController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration:
                            const InputDecoration(labelText: 'Waga (kg)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _activityLevel,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Aktywność'),
                  items: EnumLabels.activityLevels.entries
                      .map(
                        (e) => DropdownMenuItem(
                          value: e.key,
                          child: Text(e.value, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _activityLevel = val);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _goalType,
                  decoration: const InputDecoration(labelText: 'Cel'),
                  items: EnumLabels.goalTypes.entries
                      .map(
                        (e) =>
                            DropdownMenuItem(value: e.key, child: Text(e.value)),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _goalType = val);
                  },
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleRegister,
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Colors.white,
                    ),
                  )
                : const Text('Zarejestruj'),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: widget.onSwitchToLogin,
            child: Text.rich(
              TextSpan(
                text: 'Masz już konto? ',
                style: TextStyle(color: p.textSecondary, fontSize: 14),
                children: const [
                  TextSpan(
                    text: 'Zaloguj się',
                    style: TextStyle(
                      color: AppColors.primeAccent,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
