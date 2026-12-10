import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import 'auth_service.dart';
import 'session.dart';

class LoginScreen extends StatefulWidget {
  final AuthService api;
  final String? notice;
  final ValueChanged<Session> onLogin;
  const LoginScreen(this.api, this.notice, this.onLogin, {super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    if (email.text.trim().isEmpty || password.text.isEmpty) {
      setState(() => error = 'Ingresa tu correo y contraseña.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final session = await widget.api.login(email.text, password.text);
      if (mounted) widget.onLogin(session);
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = error ?? widget.notice;
    return Scaffold(
      appBar: AppBar(title: const Text('Aula Familias')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text(
              'Acceso de apoderados',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 24),
            TextField(
              controller: email,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Correo electrónico',
              ),
            ),
            TextField(
              controller: password,
              enabled: !busy,
              obscureText: true,
              onSubmitted: (_) => submit(),
              decoration: const InputDecoration(labelText: 'Contraseña'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(busy ? 'Ingresando…' : 'Ingresar'),
            ),
            if (message != null && !busy)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Text(
                  message,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
