import 'package:material_ui/material_ui.dart';

import 'core/network/api_client.dart';
import 'core/ui/acp_theme.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/login_screen.dart';
import 'features/auth/session.dart';
import 'features/students/students_screen.dart';

class AulaFamilias extends StatefulWidget {
  final AuthService auth;
  const AulaFamilias(this.auth, {super.key});
  @override
  State<AulaFamilias> createState() => _AulaFamiliasState();
}

class _AulaFamiliasState extends State<AulaFamilias> {
  Session? session;
  bool checking = true;
  String? notice;
  String? failure;

  @override
  void initState() {
    super.initState();
    restore();
  }

  Future<void> restore() async {
    setState(() {
      checking = true;
      failure = null;
    });
    try {
      session = await widget.auth.restore();
    } on ApiError catch (e) {
      if (e.status == 401 || e.status == 403) {
        notice = e.message;
      } else {
        failure = e.message;
      }
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  void exit(String? message) {
    setState(() {
      session = null;
      notice = message;
      failure = null;
    });
  }

  Future<void> clearLocal() async {
    setState(() => checking = true);
    try {
      final confirmed = await widget.auth.closeStoredSession();
      if (mounted) {
        exit(
          confirmed ? null : 'Sesión cerrada en el celular. Revocación pendiente de conexión.',
        );
      }
    } on ApiError catch (e) {
      failure = e.message;
    } finally {
      if (mounted) setState(() => checking = false);
    }
  }

  Widget screen() {
    if (checking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (failure != null) {
      return Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(failure!),
                  FilledButton(
                    onPressed: restore,
                    child: const Text('Reintentar'),
                  ),
                  TextButton(
                    onPressed: clearLocal,
                    child: const Text('Borrar sesión local'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    final current = session;
    if (current == null) {
      return LoginScreen(widget.auth, notice, (value) {
        setState(() {
          session = value;
          notice = null;
        });
      });
    }
    return StudentsScreen(widget.auth, current, exit);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Aula Familias ACP',
    debugShowCheckedModeBanner: false,
    theme: buildAcpTheme(),
    home: screen(),
  );
}
