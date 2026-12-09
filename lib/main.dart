import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/sfx.dart';
import 'core/theme.dart';
import 'features/home/home_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent, statusBarIconBrightness: Brightness.light),
  );
  // Load sounds in the background: the first frame never waits on audio.
  Sfx.instance.init().catchError((Object e) => debugPrint('Sound init failed, playing silently: $e'));
  runApp(const ProviderScope(child: DawwerhaApp()));
}

class DawwerhaApp extends StatelessWidget {
  const DawwerhaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'دوّرها',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(),
      // Arabic everywhere: this also makes every layout right-to-left.
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const HomeScreen(),
    );
  }
}
