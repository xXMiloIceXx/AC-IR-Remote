import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'services/remote_repository.dart';
import 'services/monetization_service.dart';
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

  // 初始化广告与 Google Play 结算服务
  await MonetizationService().init();

  runApp(PanasonicRemoteApp(repository: repository));
}

class PanasonicRemoteApp extends StatelessWidget {
  final RemoteRepository repository;

  const PanasonicRemoteApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AC Remote',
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
