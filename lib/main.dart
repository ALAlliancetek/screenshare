import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'screens/home_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await requestAllPermissionsOnStartup();
  runApp(MyApp());
}

Future<void> requestAllPermissionsOnStartup() async {
  final permissions = [
    Permission.camera,
    Permission.microphone,
    Permission.storage,
    Permission.ignoreBatteryOptimizations,
  ];
  await permissions.request();
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'AnyDesk Clone Flutter',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
      ),
      home: HomeScreen(),
    );
  }
}
