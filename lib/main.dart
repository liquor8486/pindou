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
    return MaterialApp(
      title: 'PinDou',
      debugShowCheckedModeBanner: false,
      theme: PinDouTheme.light,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
      home: HomePage(services: services ?? AppServices.offlineForTests),
    );
  }
}
