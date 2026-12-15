import 'package:material_ui/material_ui.dart';

import '../core/model/model_service.dart';
import '../features/chat/ui/chat_screen.dart';
import '../features/chat/ui/setup_screen.dart';
import 'theme.dart';

class BartenderApp extends StatelessWidget {
  const BartenderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bartender On Device',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.dark,
      // flutter_markdown_plus still imports the legacy material.dart; bridge
      // its Theme/MaterialLocalizations lookups to the new material_ui theme.
      // material_ui 1.12 marks the bridge as temporary but has no replacement.
      builder: (context, child) =>
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(child: child!),
      home: const _Bootstrap(),
    );
  }
}

class _Bootstrap extends StatefulWidget {
  const _Bootstrap();

  @override
  State<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends State<_Bootstrap> {
  Widget? _initialScreen;

  @override
  void initState() {
    super.initState();
    _decideInitialScreen();
  }

  Future<void> _decideInitialScreen() async {
    try {
      final installed = await ModelService.instance.isModelInstalled();
      if (!mounted) return;
      setState(() {
        _initialScreen = installed ? const ChatScreen() : const SetupScreen();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _initialScreen = const SetupScreen());
    }
  }

  @override
  Widget build(BuildContext context) {
    return _initialScreen ??
        const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
