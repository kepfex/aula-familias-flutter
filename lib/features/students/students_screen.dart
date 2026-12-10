import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../auth/auth_service.dart';
import '../auth/session.dart';
import '../notifications/push_test_card.dart';
import 'student.dart';
import 'student_service.dart';

class StudentsScreen extends StatefulWidget {
  final AuthService auth;
  final Session session;
  final ValueChanged<String?> onExit;
  const StudentsScreen(this.auth, this.session, this.onExit, {super.key});
  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen>
    with WidgetsBindingObserver {
  late Session current;
  List<Student> students = [];
  String? error;
  bool loading = false;
  bool leaving = false;
  Timer? renewal;

  @override
  void initState() {
    super.initState();
    current = widget.session;
    WidgetsBinding.instance.addObserver(this);
    loadStudents();
  }

  @override
  void dispose() {
    renewal?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      loadStudents();
    } else {
      renewal?.cancel();
    }
  }

  void scheduleRenewal() {
    if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    final remaining = current.expiresAt.difference(DateTime.now());
    if (remaining <= Duration.zero) return;
    final delay = remaining > const Duration(minutes: 2)
        ? remaining - const Duration(seconds: 90)
        : remaining ~/ 2;
    if (delay >= const Duration(seconds: 5)) {
      renewal = Timer(delay, loadStudents);
    }
  }

  Future<void> loadStudents() async {
    if (loading || leaving) return;
    renewal?.cancel();
    setState(() {
      loading = true;
      students = [];
      error = null;
    });
    try {
      current = await widget.auth.renewIfNeeded(current);
      final service = StudentService(widget.auth.api);
      List<Student> rows;
      try {
        rows = await service.students(current.token);
      } on ApiError catch (e) {
        if (e.status != 401) rethrow;
        current = await widget.auth.renewIfNeeded(current, force: true);
        rows = await service.students(current.token);
      }
      if (!mounted) return;
      students = rows;
      scheduleRenewal();
    } on ApiError catch (e) {
      if (!mounted) return;
      error = e.message;
      if (e.status == 401 || e.status == 403) {
        try {
          await widget.auth.forget();
          if (mounted) widget.onExit(e.message);
        } on ApiError catch (storageError) {
          error = storageError.message;
        }
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> logout() async {
    if (leaving || loading) return;
    renewal?.cancel();
    setState(() {
      leaving = true;
      students = [];
    });
    try {
      final confirmed = await widget.auth.logout(current);
      if (mounted) {
        widget.onExit(
          confirmed ? null : 'Sesión cerrada en el celular. No se confirmó el cierre en el servidor.',
        );
      }
    } on ApiError catch (e) {
      if (mounted) {
        setState(() {
          leaving = false;
          error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (leaving) {
      return const Scaffold(body: Center(child: Text('Cerrando sesión…')));
    }
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis estudiantes'),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            onPressed: loading ? null : loadStudents,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: loadStudents,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                color: colors.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.account_circle_outlined),
                  title: Text(current.email),
                  subtitle: Text('Apoderado · ${current.code ?? "Sin código"}'),
                ),
              ),
              if (kDebugMode) const PushTestCard(),
              const SizedBox(height: 16),
              if (loading)
                const LinearProgressIndicator()
              else if (error != null) ...[
                Text(error!),
                TextButton(
                  onPressed: loadStudents,
                  child: const Text('Reintentar'),
                ),
              ] else if (students.isEmpty)
                const Text('Aún no tienes estudiantes vinculados.')
              else
                for (final student in students)
                  Card(
                    key: ValueKey(student.id),
                    child: ListTile(
                      leading: const Icon(Icons.school_outlined),
                      title: Text(student.name),
                      subtitle: Text(student.code),
                    ),
                  ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: OutlinedButton.icon(
            onPressed: loading ? null : logout,
            icon: const Icon(Icons.logout),
            label: const Text('Cerrar sesión'),
          ),
        ),
      ),
    );
  }
}
