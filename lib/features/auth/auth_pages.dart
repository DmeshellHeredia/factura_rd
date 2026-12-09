import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'session_controller.dart';
import '../home/h2_pages.dart';
import '../invoices/invoice_page.dart';
import '../dashboard/dashboard_page.dart';
import '../profile/profile_photo_panel.dart';
import '../content/content_page.dart';
import '../content/content_repository.dart';

class AuthSessionGate extends StatefulWidget {
  const AuthSessionGate({super.key});
  @override
  State<AuthSessionGate> createState() => _GateState();
}

class _GateState extends State<AuthSessionGate> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<SessionController>().onForeground();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    Widget page = switch (session.status) {
      SessionStatus.initializing || SessionStatus.authenticating =>
        const Center(child: CircularProgressIndicator()),
      SessionStatus.unauthenticated => const _PublicFlow(),
      SessionStatus.passwordChangeRequired => const _PasswordPage(
        requiredChange: true,
      ),
      SessionStatus.authenticated => const _AuthenticatedHome(),
      SessionStatus.validationPending => _PendingPage(session: session),
      SessionStatus.storageFailure => _PendingPage(session: session),
    };
    return Scaffold(
      appBar: AppBar(
        title: const Text('FacturaRD'),
        actions: [
          if (session.status == SessionStatus.authenticated)
            IconButton(
              tooltip: 'Contenido',
              icon: const Icon(Icons.article_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ContentPage(
                    repository: ContentRepository(session, session),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(child: page),
    );
  }
}

enum _PublicPage { login, register, reset, temporary }

class _PublicFlow extends StatefulWidget {
  const _PublicFlow();
  @override
  State<_PublicFlow> createState() => _PublicFlowState();
}

class _PublicFlowState extends State<_PublicFlow> {
  _PublicPage page = _PublicPage.login;
  String? temporary;
  String? registeredEmail;
  @override
  void dispose() {
    temporary = null;
    super.dispose();
  }

  void backToLogin() => setState(() {
    temporary = null;
    page = _PublicPage.login;
  });
  @override
  Widget build(BuildContext context) => switch (page) {
    _PublicPage.login => _Login(
      initialEmail: registeredEmail,
      onPage: (value) => setState(() => page = value),
    ),
    _PublicPage.register => _Register(
      onBack: () => setState(() => page = _PublicPage.login),
      onRegistered: (value) => setState(() {
        registeredEmail = value;
        page = _PublicPage.login;
      }),
    ),
    _PublicPage.reset => _Reset(
      onBack: () => setState(() => page = _PublicPage.login),
      onTemporary: (value) => setState(() {
        temporary = value;
        page = _PublicPage.temporary;
      }),
    ),
    _PublicPage.temporary => _Temporary(
      value: temporary ?? '',
      onBack: backToLogin,
    ),
  };
}

class _Login extends StatefulWidget {
  const _Login({required this.onPage, this.initialEmail});
  final ValueChanged<_PublicPage> onPage;
  final String? initialEmail;
  @override
  State<_Login> createState() => _LoginState();
}

class _LoginState extends State<_Login> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  bool visible = false;
  @override
  void initState() {
    super.initState();
    email.text = widget.initialEmail ?? '';
  }

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionController>();
    return _Layout(
      title: 'Iniciar sesión',
      message: s.message,
      child: Form(
        key: form,
        child: Column(
          children: [
            _email(email, key: const Key('login-email')),
            const SizedBox(height: 12),
            _password(
              password,
              visible,
              () => setState(() => visible = !visible),
              key: const Key('login-password'),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: s.isBusy || s.isActionBlocked(AuthAction.login)
                  ? null
                  : () {
                      if (form.currentState!.validate()) {
                        s.login(
                          email: email.text.trim(),
                          password: password.text,
                        );
                      }
                    },
              child: const Text('Iniciar sesión'),
            ),
            TextButton(
              onPressed: s.isBusy
                  ? null
                  : () => widget.onPage(_PublicPage.register),
              child: const Text('Crear cuenta'),
            ),
            TextButton(
              onPressed: s.isBusy
                  ? null
                  : () => widget.onPage(_PublicPage.reset),
              child: const Text('Recuperar contraseña'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Register extends StatefulWidget {
  const _Register({required this.onBack, required this.onRegistered});
  final VoidCallback onBack;
  final ValueChanged<String> onRegistered;
  @override
  State<_Register> createState() => _RegisterState();
}

class _RegisterState extends State<_Register> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final name = TextEditingController();
  final last = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool visible = false;
  bool completed = false;
  Timer? returnTimer;

  Future<void> submit(SessionController session) async {
    if (completed || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final submittedEmail = email.text.trim();
    final success = await session.register(
      email: submittedEmail,
      firstName: name.text.trim(),
      lastName: last.text.trim(),
      password: password.text,
    );
    if (!mounted || !success) return;
    password.clear();
    confirmation.clear();
    setState(() => completed = true);
    returnTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) widget.onRegistered(submittedEmail);
    });
  }

  @override
  void dispose() {
    returnTimer?.cancel();
    email.dispose();
    name.dispose();
    last.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionController>();
    if (completed) {
      return _Layout(
        title: 'Cuenta creada',
        child: Column(
          children: const [
            Icon(Icons.check_circle, size: 56, color: Color(0xff156b57)),
            SizedBox(height: 12),
            Text(
              'Registro completado. Ya puedes iniciar sesión.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    return _Layout(
      title: 'Crear cuenta',
      message: s.message,
      child: Form(
        key: form,
        child: Column(
          children: [
            _email(email),
            const SizedBox(height: 12),
            _required(name, 'Nombre'),
            const SizedBox(height: 12),
            _required(last, 'Apellido'),
            const SizedBox(height: 12),
            _password(
              password,
              visible,
              () => setState(() => visible = !visible),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: confirmation,
              obscureText: !visible,
              decoration: const InputDecoration(
                labelText: 'Confirmar contraseña',
                border: OutlineInputBorder(),
              ),
              validator: (value) => value != password.text
                  ? 'Las contraseñas no coinciden.'
                  : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: s.isBusy || s.isActionBlocked(AuthAction.register)
                  ? null
                  : () => submit(s),
              child: const Text('Registrarme'),
            ),
            if (s.isBusy) ...[
              const SizedBox(height: 12),
              const Center(child: CircularProgressIndicator()),
            ],
            TextButton(
              onPressed: s.isBusy ? null : widget.onBack,
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Reset extends StatefulWidget {
  const _Reset({required this.onBack, required this.onTemporary});
  final VoidCallback onBack;
  final ValueChanged<String> onTemporary;
  @override
  State<_Reset> createState() => _ResetState();
}

class _ResetState extends State<_Reset> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionController>();
    return _Layout(
      title: 'Recuperar contraseña',
      message: s.message,
      child: Form(
        key: form,
        child: Column(
          children: [
            _email(email),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: s.isBusy || s.isActionBlocked(AuthAction.reset)
                  ? null
                  : () async {
                      if (!form.currentState!.validate()) return;
                      final value = await s.resetPassword(
                        email: email.text.trim(),
                      );
                      if (mounted && value != null) widget.onTemporary(value);
                    },
              child: const Text('Generar clave temporal'),
            ),
            TextButton(
              onPressed: s.isBusy ? null : widget.onBack,
              child: const Text('Volver'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Temporary extends StatelessWidget {
  const _Temporary({required this.value, required this.onBack});
  final String value;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context) => _Layout(
    title: 'Clave temporal',
    child: Column(
      children: [
        const Text('Anótala ahora. No se guardará en el dispositivo.'),
        const SizedBox(height: 12),
        Text(
          value,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        TextButton(
          onPressed: onBack,
          child: const Text('Volver a iniciar sesión'),
        ),
      ],
    ),
  );
}

class _PasswordPage extends StatefulWidget {
  const _PasswordPage({required this.requiredChange, this.onCancel});
  final bool requiredChange;
  final VoidCallback? onCancel;
  @override
  State<_PasswordPage> createState() => _PasswordPageState();
}

class _PasswordPageState extends State<_PasswordPage> {
  final form = GlobalKey<FormState>();
  final current = TextEditingController();
  final next = TextEditingController();
  final confirmation = TextEditingController();
  bool visible = false;
  @override
  void dispose() {
    current.dispose();
    next.dispose();
    confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionController>();
    return _Layout(
      title: widget.requiredChange
          ? 'Debes cambiar tu contraseña'
          : 'Cambiar contraseña',
      message: s.message,
      child: Form(
        key: form,
        child: Column(
          children: [
            if (!widget.requiredChange)
              _password(
                current,
                visible,
                () => setState(() => visible = !visible),
                label: 'Contraseña actual',
              ),
            if (!widget.requiredChange) const SizedBox(height: 12),
            _password(
              next,
              visible,
              () => setState(() => visible = !visible),
              label: 'Nueva contraseña',
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: confirmation,
              obscureText: !visible,
              decoration: const InputDecoration(
                labelText: 'Confirmar contraseña nueva',
                border: OutlineInputBorder(),
              ),
              validator: (value) =>
                  value != next.text ? 'Las contraseñas no coinciden.' : null,
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: s.isBusy || s.isActionBlocked(AuthAction.change)
                  ? null
                  : () {
                      if (form.currentState!.validate()) {
                        s.changePassword(
                          newPassword: next.text,
                          currentPassword: widget.requiredChange
                              ? null
                              : current.text,
                        );
                      }
                    },
              child: const Text('Actualizar contraseña'),
            ),
            if (widget.requiredChange)
              TextButton(
                onPressed: s.logout,
                child: const Text('Cerrar sesión'),
              ),
            if (!widget.requiredChange)
              TextButton(
                onPressed: s.isBusy ? null : widget.onCancel,
                child: const Text('Cancelar'),
              ),
          ],
        ),
      ),
    );
  }
}

class _AuthenticatedHome extends StatefulWidget {
  const _AuthenticatedHome();
  @override
  State<_AuthenticatedHome> createState() => _AuthenticatedHomeState();
}

class _AuthenticatedHomeState extends State<_AuthenticatedHome> {
  int index = 4;
  final visited = <int>{4};
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(
        child: IndexedStack(
          index: index,
          children: [
            visited.contains(0)
                ? const DashboardPage()
                : const SizedBox.shrink(),
            visited.contains(1) ? const ClientsPage() : const SizedBox.shrink(),
            visited.contains(2)
                ? const ProductsPage()
                : const SizedBox.shrink(),
            visited.contains(3)
                ? InvoicePage(
                    key: ValueKey(
                      'invoice-${context.watch<SessionController>().user?['id'] ?? ''}',
                    ),
                    ownerId:
                        '${context.watch<SessionController>().user?['id'] ?? ''}',
                    visible: index == 3,
                    onClients: () => setState(() {
                      index = 1;
                      visited.add(1);
                    }),
                    onProducts: () => setState(() {
                      index = 2;
                      visited.add(2);
                    }),
                  )
                : const SizedBox.shrink(),
            const _AccountPage(),
          ],
        ),
      ),
      NavigationBar(
        height: MediaQuery.orientationOf(context) == Orientation.landscape
            ? 64
            : 80,
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() {
          index = value;
          visited.add(value);
        }),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Inicio',
          ),
          NavigationDestination(
            icon: Icon(Icons.people_outline),
            label: 'Clientes',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Productos',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Facturas',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            label: 'Cuenta',
          ),
        ],
      ),
    ],
  );
}

class _AccountPage extends StatefulWidget {
  const _AccountPage();
  @override
  State<_AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<_AccountPage> {
  bool changing = false;
  @override
  Widget build(BuildContext context) {
    final s = context.watch<SessionController>();
    if (changing && s.message == 'Contraseña actualizada.') changing = false;
    if (changing) {
      return _PasswordPage(
        requiredChange: false,
        onCancel: () => setState(() => changing = false),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        const ProfilePhotoPanel(),
        const Text('Sesión autenticada'),
        if (s.message != null) Text(s.message!),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: s.isBusy ? null : () => setState(() => changing = true),
          child: const Text('Cambiar contraseña'),
        ),
        TextButton(onPressed: s.logout, child: const Text('Cerrar sesión')),
      ],
    );
  }
}

class _PendingPage extends StatelessWidget {
  const _PendingPage({required this.session});
  final SessionController session;
  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          session.isDeletionPending
              ? 'Eliminación local pendiente'
              : session.status == SessionStatus.storageFailure
              ? 'Lectura de sesión segura pendiente'
              : 'Validación de sesión pendiente',
        ),
        Text(session.message ?? ''),
        FilledButton(
          onPressed: session.canRetryPending ? session.retryPending : null,
          child: const Text('Reintentar'),
        ),
        TextButton(
          onPressed: session.isBusy ? null : session.logout,
          child: const Text('Cerrar sesión'),
        ),
      ],
    ),
  );
}

class _Layout extends StatelessWidget {
  const _Layout({required this.title, required this.child, this.message});
  final String title;
  final Widget child;
  final String? message;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) => SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: c.maxHeight),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                if (message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(message!, textAlign: TextAlign.center),
                  ),
                const SizedBox(height: 24),
                child,
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Widget _email(TextEditingController controller, {Key? key}) => TextFormField(
  key: key,
  controller: controller,
  keyboardType: TextInputType.emailAddress,
  decoration: const InputDecoration(
    labelText: 'Correo electrónico',
    border: OutlineInputBorder(),
  ),
  validator: (v) {
    final email = v?.trim() ?? '';
    final at = email.indexOf('@');
    return at <= 0 ||
            at == email.length - 1 ||
            email.contains(' ') ||
            email.lastIndexOf('@') != at
        ? 'Ingresa un correo válido.'
        : null;
  },
);
Widget _required(TextEditingController controller, String label) =>
    TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      validator: (v) =>
          v == null || v.trim().isEmpty ? '$label es obligatorio.' : null,
    );
Widget _password(
  TextEditingController controller,
  bool visible,
  VoidCallback toggle, {
  String label = 'Contraseña',
  Key? key,
}) => TextFormField(
  key: key,
  controller: controller,
  obscureText: !visible,
  enableSuggestions: false,
  autocorrect: false,
  decoration: InputDecoration(
    labelText: label,
    border: const OutlineInputBorder(),
    suffixIcon: IconButton(
      onPressed: toggle,
      icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
    ),
  ),
  validator: (v) => v == null || v.length < 6
      ? 'La contraseña debe tener al menos 6 caracteres.'
      : null,
);
