import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/remote_repository.dart';
import 'ui/remote_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Set immersive status bar styling
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  final repository = RemoteRepository();
  await repository.init();

  runApp(PanasonicRemoteApp(repository: repository));
}

class PanasonicRemoteApp extends StatelessWidget {
  final RemoteRepository repository;

  const PanasonicRemoteApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Panasonic 空调遥控',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        colorSchemeSeed: Colors.blueAccent,
        fontFamily: null,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.blueAccent,
        fontFamily: null,
      ),
      home: RemoteScreen(repository: repository),
    );
  }
}
