import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'l10n/app_localizations.dart';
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

  await AppLocaleController.instance.init();

  final repository = RemoteRepository();
  await repository.init();

  // 初始化广告与 Google Play 结算服务
  await MonetizationService().init();

  runApp(AcRemoteApp(repository: repository));
}

class AcRemoteApp extends StatelessWidget {
  final RemoteRepository repository;

  const AcRemoteApp({super.key, required this.repository});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppLocaleController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'AC Remote',
          debugShowCheckedModeBanner: false,
          locale: AppLocaleController.instance.locale,
          supportedLocales: const [
            Locale('zh'),
            Locale('ms'),
            Locale('en'),
          ],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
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
      },
    );
  }
}
