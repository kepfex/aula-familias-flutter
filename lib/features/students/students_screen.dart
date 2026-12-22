import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/network/api_client.dart';
import '../../core/ui/acp_theme.dart';
import '../auth/auth_service.dart';
import '../auth/session.dart';
import '../notifications/device_status.dart';
import '../notifications/firebase_gateway.dart';
import '../notifications/notification_intro.dart';
import '../notifications/push_probe.dart';
import 'family_data.dart';
import 'family_charts.dart';
import 'student.dart';
import 'student_selector.dart';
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
  late final NotificationIntroPreference notificationIntro;

  @override
  void initState() {
    super.initState();
    current = widget.session;
    notificationIntro = NotificationIntroPreference.forSession(current);
    probe = PushProbe(
      FirebaseGateway(),
      () {
        if (mounted) setState(() {});
      },
      (value) async {
        await widget.auth.api.request(
          '/guardian/push-device',
          token: current.token,
          method: value == null ? 'DELETE' : 'PUT',
          body: value == null ? null : {'fcm_token': value},
        );
      },
      onNotice: () {
        if (!mounted || leaving) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Recibiste un aviso del colegio.'),
            action: SnackBarAction(
              label: 'Ver avisos',
              onPressed: () {
                if (mounted && !leaving) navigate(2);
              },
            ),
          ),
        );
        refreshData();
      },
    );
    WidgetsBinding.instance.addObserver(this);
    unawaited(loadNotificationIntro());
    loadStudents();
  }

  Future<void> loadNotificationIntro() async {
    await notificationIntro.load();
    if (mounted && !leaving) setState(() {});
  }

  void chooseNotificationIntro({required bool activate}) {
    if (!mounted ||
        leaving ||
        loading ||
        !notificationIntro.shouldShow(probe.status)) {
      return;
    }
    // Ocultar inmediatamente para evitar una segunda activación por doble toque.
    unawaited(notificationIntro.dismiss());
    setState(() {
      if (activate) tab = 3; // Mi cuenta informa el estado de la vinculación.
    });
    if (activate) unawaited(probe.activate());
  }

  @override
  void dispose() {
    renewal?.cancel();
    probe.dispose();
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
      resetData();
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
      if (!students.any((s) => s.id == selected)) {
        selected = students.isEmpty ? null : students.first.id;
      }
      scheduleRenewal();
      unawaited(probe.activate(ask: false));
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
      if (mounted) {
        setState(() => loading = false);
        if (error == null && !leaving) await refreshData();
      }
    }
  }

  Future<void> logout() async {
    if (leaving || loading) return;
    renewal?.cancel();
    setState(() {
      leaving = true;
      resetData();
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

  late final PushProbe probe;
  int tab = 0;
  int? selected;
  Period period = Period.day;
  DateTime anchor = limaToday();
  int generation = 0;
  RowData? report;
  List<RowData> notices = [];
  int? next;
  int unread = 0;
  bool fetching = false;
  bool paging = false;
  String? reportError;
  String? inboxError;
  final reading = <int>{};
  static const inbox = '/guardian/students/notices';

  void resetData() {
    generation++;
    notices = [];
    unread = 0;
    next = null;
    report = null;
    fetching = paging = false;
    reportError = inboxError = null;
    reading.clear();
  }

  void navigate(int value) {
    setState(() => tab = value);
    if (value < 3) unawaited(refreshData());
  }

  bool valid(int version) => mounted && generation == version && !leaving;

  Future<void> refreshData() async {
    if (loading || leaving || error != null || !mounted) return;
    final version = ++generation;
    setState(() {
      fetching = true;
      paging = false;
      report = null;
      reportError = inboxError = null;
      reading.clear();
    });
    await Future.wait([
      if (selected != null && tab < 2) fetchReport(version),
      fetchNotices(version),
    ]);
    if (valid(version)) setState(() => fetching = false);
  }

  Future<void> fetchReport(int version) async {
    final mode = tab == 0 ? Period.month : period;
    final date = tab == 0 ? limaToday() : anchor;
    try {
      final data = await widget.auth.api.request(
        '/guardian/students/$selected/attendance/${mode.name}/${isoDay(date)}',
        token: current.token,
      );
      if (valid(version)) setState(() => report = data);
    } on ApiError catch (e) {
      if (!valid(version)) return;
      if (e.status == 401 || e.status == 403 || e.status == 404) {
        setState(() {
          resetData();
          students = [];
          error = 'Actualiza tus vínculos y verifica el acceso al historial.';
        });
        return;
      }
      setState(() => reportError = 'No se pudo consultar la asistencia.');
    }
  }

  Future<void> fetchNotices(int version, {bool more = false}) async {
    if (more && (paging || fetching || next == null)) return;
    final path = more ? '$inbox/$next' : inbox;
    setState(() {
      paging = more;
      inboxError = null;
    });
    try {
      final data = await widget.auth.api.request(path, token: current.token);
      if (!valid(version)) return;
      setState(() {
        notices = [if (more) ...notices, ...rowsOf(data)];
        next = data['next'] as int?;
        unread = data['unread'] as int;
      });
    } on ApiError catch (e) {
      if (!valid(version)) return;
      setState(() {
        if (!more || e.status == 401 || e.status == 403) {
          notices = [];
          unread = 0;
          next = null;
        }
        inboxError = 'No se pudieron cargar los avisos.';
      });
    } finally {
      if (valid(version)) setState(() => paging = false);
    }
  }

  Future<void> markRead(RowData row) async {
    final version = generation;
    final id = row['id'] as int;
    if (fetching || paging || !reading.add(id)) return;
    setState(() {});
    try {
      await widget.auth.api.request(
        '$inbox/$id/read',
        token: current.token,
        method: 'PUT',
      );
      if (!valid(version)) return;
      setState(() {
        row['read_at'] = true;
        if (unread > 0) unread--;
      });
    } on ApiError {
      if (mounted && valid(version)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo marcar como leído.')),
        );
        await refreshData();
      }
    } finally {
      if (valid(version)) setState(() => reading.remove(id));
    }
  }

  Widget heading(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(2, 16, 2, 10),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget retry(String message) => Column(
    children: [
      Text(message),
      TextButton(onPressed: loadStudents, child: const Text('Reintentar')),
    ],
  );

  Widget selector() => StudentSelector(
    students: students,
    selected: selected,
    onSelected: (id) {
      if (id == selected) return;
      setState(() => selected = id);
      refreshData();
    },
  );

  void move(int direction) {
    final target = period.move(anchor, direction);
    if (target.isAfter(limaToday()) || target.year < 1900) return;
    setState(() => anchor = target);
    refreshData();
  }

  Future<void> chooseDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: anchor,
      firstDate: DateTime(1900),
      lastDate: limaToday(),
      helpText: 'Selecciona una fecha',
      confirmText: 'Elegir',
      cancelText: 'Cancelar',
    );
    if (!mounted || date == null || leaving || tab != 1) return;
    setState(() => anchor = DateTime.utc(date.year, date.month, date.day));
    await refreshData();
  }

  List<Widget> filters() => [
    Center(
      child: Wrap(
        spacing: 8,
        children: [
          for (final choice in Period.values)
            ChoiceChip(
              label: Text(choice.label),
              selected: period == choice,
              onSelected: (_) {
                setState(() => period = choice);
                refreshData();
              },
            ),
        ],
      ),
    ),
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: 'Anterior',
          onPressed: () => move(-1),
          icon: const Icon(Icons.chevron_left),
        ),
        Flexible(
          child: TextButton.icon(
            onPressed: chooseDate,
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text(shortDay(isoDay(anchor))),
          ),
        ),
        IconButton(
          tooltip: 'Siguiente',
          onPressed: period.move(anchor, 1).isAfter(limaToday())
              ? null
              : () => move(1),
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    ),
    Center(
      child: TextButton(
        onPressed: () {
          setState(() => anchor = limaToday());
          refreshData();
        },
        child: const Text('Volver a hoy'),
      ),
    ),
  ];

  Widget dayCard(RowData day, {bool today = false}) {
    final marks = rowsOf(day, 'marks');
    final closed = day['closed'] == true;
    final title = today ? 'Hoy' : shortDay(day['date'] as String);
    final state = closed ? day['label'].toString() : 'En curso';
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const AcpIconTile(Icons.calendar_today_outlined),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.titleMedium),
                      if (today)
                        Text(shortDay(day['date'] as String),
                          style: theme.textTheme.bodySmall),
                      const SizedBox(height: 5),
                      AcpPill(state, tone: AcpTone.attendance(state)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (marks.isEmpty)
              Text('Sin marcaciones', style: theme.textTheme.bodyMedium?.copyWith(
                color: acpMuted,
              )),
            for (final mark in marks) ...[
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 11),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      mark['event'] == 'Entrada' ? Icons.login : Icons.logout,
                      size: 20, color: acpMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(mark['event'].toString(),
                            style: theme.textTheme.titleSmall),
                          const SizedBox(height: 4),
                          Text(mark['time'] as String,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            )),
                          const SizedBox(height: 4),
                          AcpPill(
                            mark['label'].toString(),
                            tone: AcpTone.attendance(mark['label'].toString()),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<Widget> attendance() {
    if (students.isEmpty) {
      return [heading('Aún no tienes estudiantes vinculados.')];
    }
    final data = report;
    final days = data == null ? <RowData>[] : rowsOf(data);
    final today = days.where((d) => d['date'] == isoDay(limaToday()));
    return [
      selector(),
      if (tab == 1) ...filters(),
      if (reportError != null) retry(reportError!),
      if (data != null && tab == 0) ...[
        if (today.isEmpty)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.all(14),
              leading: const AcpIconTile(Icons.calendar_today_outlined),
              title: const Text('Hoy · Sin marcaciones'),
              subtitle: Text(shortDay(isoDay(limaToday()))),
            ),
          )
        else
          dayCard(today.first, today: true),
        OutlinedButton.icon(
          onPressed: () {
            anchor = limaToday();
            period = Period.day;
            navigate(1);
          },
          icon: const Icon(Icons.history),
          label: const Text('Ver historial de asistencia'),
        ),
        heading('Este mes · hasta el ${shortDay(data["to"] as String)}'),
        FamilyCharts(days),
      ] else if (data != null) ...[
        heading(
          data['from'] == data['to']
              ? 'Registro del día'
              : '${shortDay(data["from"] as String)} – ${shortDay(data["to"] as String)}',
        ),
        if (days.isEmpty)
          const Card(
            child: ListTile(
              contentPadding: EdgeInsets.all(16),
              leading: AcpIconTile(Icons.event_busy_outlined, tone: AcpTone.neutral),
              title: Text('Sin registros en este periodo.'),
            ),
          ),
        for (final day in days) dayCard(day),
      ],
    ];
  }

  List<Widget> messages() {
    final names = {for (final s in students) s.id: s.name};
    String? previous;
    final cards = <Widget>[];
    for (final row in notices) {
      final stamp = row['recorded_at'] as String;
      final date = shortDay(stamp);
      if (previous != date) cards.add(heading(date));
      previous = date;
      final fresh = row['read_at'] == null;
      cards.add(
        Card(
          color: fresh
              ? Theme.of(context).colorScheme.secondaryContainer
              : null,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: fresh ? AcpTone.info.border : acpBorder),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.all(14),
            leading: AcpIconTile(
              fresh ? Icons.mark_email_unread_outlined : Icons.drafts_outlined,
              tone: fresh ? AcpTone.info : AcpTone.neutral,
            ),
            title: Text(names[row['student_id']] ?? 'Estudiante',
              style: Theme.of(context).textTheme.titleMedium),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('${row["event"]} · ${stamp.substring(11, 16)}'),
                  const SizedBox(height: 4),
                  Text(fresh ? 'Marcar como leído' : 'Leído',
                    style: TextStyle(
                      color: fresh ? acpBlue : acpMuted,
                      fontWeight: fresh ? FontWeight.w700 : FontWeight.w400,
                    )),
                ],
              ),
            ),
            onTap: fresh && !reading.contains(row['id']) && !fetching && !paging
                ? () => markRead(row)
                : null,
          ),
        ),
      );
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
        child: Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Avisos de asistencia',
              style: Theme.of(context).textTheme.titleMedium),
            AcpPill('$unread sin leer',
              tone: unread > 0 ? AcpTone.info : AcpTone.neutral),
          ],
        ),
      ),
      ...cards,
      if (inboxError != null)
        retry(inboxError!)
      else if (!fetching && notices.isEmpty)
        const Text('Todavía no hay avisos.'),
      if (paging)
        const LinearProgressIndicator()
      else if (next != null)
        TextButton(
          onPressed: fetching || reading.isNotEmpty
              ? null
              : () => fetchNotices(generation, more: true),
          child: const Text('Ver anteriores'),
        ),
    ];
  }

  List<Widget> options() => [
    Card(
      child: ListTile(
        contentPadding: const EdgeInsets.all(14),
        leading: const AcpIconTile(Icons.person_outline),
        title: Text(current.email,
          style: Theme.of(context).textTheme.titleMedium),
        subtitle: Text('Apoderado · ${current.code ?? "Sin código"}'),
      ),
    ),
    DeviceStatus(probe),
    heading('Mis estudiantes'),
    if (students.isEmpty && !loading && error == null)
      const Text('Aún no tienes estudiantes vinculados.'),
    if (students.isNotEmpty)
      Card(
        child: Column(
          children: [
            for (var i = 0; i < students.length; i++) ...[
              if (i > 0) const Divider(indent: 16, endIndent: 16),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 5,
                ),
                leading: const AcpIconTile(Icons.school_outlined),
                title: Text(students[i].name,
                  style: Theme.of(context).textTheme.titleSmall),
                subtitle: Text(students[i].code),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  selected = students[i].id;
                  navigate(0);
                },
              ),
            ],
          ],
        ),
      ),
    OutlinedButton.icon(
      onPressed: loading ? null : logout,
      icon: const Icon(Icons.logout),
      label: const Text('Cerrar sesión'),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    if (leaving) {
      return const Scaffold(body: Center(child: Text('Cerrando sesión…')));
    }
    return Scaffold(
      appBar: AppBar(
        title: tab == 0
            ? Row(
                children: [
                  Image.asset(acpCrest, width: 25, height: 30,
                    fit: BoxFit.contain, excludeFromSemantics: true),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Aula Familias ACP',
                    overflow: TextOverflow.ellipsis)),
                ],
              )
            : Text(['Aula Familias ACP', 'Asistencia', 'Notificaciones', 'Mi cuenta'][tab]),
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
            key: ValueKey(tab),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              if (loading || fetching) const LinearProgressIndicator(),
              if (error != null) retry(error!),
              if (tab == 3)
                ...options()
              else if (!loading && error == null) ...[
                if (tab == 0 && notificationIntro.shouldShow(probe.status))
                  NotificationIntroCard(
                    onActivate: () => chooseNotificationIntro(activate: true),
                    onLater: () => chooseNotificationIntro(activate: false),
                  ),
                if (tab == 2) ...messages() else ...attendance(),
              ],
            ],
          ),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: navigate,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Inicio',
          ),
          const NavigationDestination(
            icon: Icon(Icons.date_range),
            label: 'Asistencia',
          ),
          NavigationDestination(
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text('$unread'),
              child: const Icon(Icons.notifications_outlined),
            ),
            label: 'Avisos',
          ),
          const NavigationDestination(icon: Icon(Icons.person_outline), label: 'Cuenta'),
        ],
      ),
    );
  }
}
