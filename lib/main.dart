import 'package:material_ui/material_ui.dart';

import 'src/features/home/home_page.dart';
import 'src/services/app_services.dart';
import 'src/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final services = await AppServices.create();
  runApp(PinDouApp(services: services));
}

class PinDouApp extends StatelessWidget {
  const PinDouApp({this.services, super.key});

  final AppServices? services;

  @override
  Widget build(BuildContext context) {
    final appServices = services ?? AppServices.offlineForTests;
    return ListenableBuilder(
      listenable: appServices.settings,
      builder: (context, _) => MaterialApp(
        title: 'PinDou',
        debugShowCheckedModeBanner: false,
        theme: PinDouTheme.light,
        darkTheme: PinDouTheme.dark,
        themeMode: appServices.settings.themeMode,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
        home: HomePage(services: appServices),
      ),
    );
  }
}
