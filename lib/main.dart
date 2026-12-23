import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'actions.dart';
import 'screens/files.dart';
import 'screens/login.dart';
import 'session.dart';
import 'theme.dart';
import 'transfers.dart';
import 'widgets/transfer_card.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge).ignore();
  final session = await Session.open();
  final transfers = Transfers();
  session.busy = () => transfers.busy;
  runApp(LumbungApp(session, transfers));
  Future<void>.delayed(const Duration(seconds: 5), session.files.trim).ignore(); // not while the app starts
}

class LumbungApp extends StatefulWidget {
  const LumbungApp(this.session, this.transfers, {super.key});
  final Session session;
  final Transfers transfers;

  @override
  State<LumbungApp> createState() => _LumbungAppState();
}

class _LumbungAppState extends State<LumbungApp> {
  final _navigator = GlobalKey<NavigatorState>();
  static final _light = themeFor(Brightness.light);
  static final _dark = themeFor(Brightness.dark);

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_sessionChanged);
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    super.dispose();
  }

  /// Logged out: nothing stays open above the login page.
  void _sessionChanged() {
    if (widget.session.api == null) _navigator.currentState?.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) => SessionScope(
    session: widget.session,
    child: TransferScope(
      transfers: widget.transfers,
      child: Builder(
        builder: (context) => MaterialApp(
          title: 'Lumbung',
          debugShowCheckedModeBanner: false,
          navigatorKey: _navigator,
          theme: _light,
          darkTheme: _dark,
          themeMode: context.session.theme,
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: (context.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: Colors.transparent,
              systemNavigationBarContrastEnforced: false,
            ),
            child: WithTransferCard(child: child!),
          ),
          home: Builder(builder: (context) => context.session.api == null ? const LoginScreen() : FilesScreen(key: ObjectKey(context.session.api))),
        ),
      ),
    ),
  );
}
