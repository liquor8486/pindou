import 'package:material_ui/material_ui.dart';

import 'src/features/home/home_page.dart';
import 'src/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PinDouApp());
}

class PinDouApp extends StatelessWidget {
  const PinDouApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PinDou',
      debugShowCheckedModeBanner: false,
      theme: PinDouTheme.light,
      home: const HomePage(),
    );
  }
}
