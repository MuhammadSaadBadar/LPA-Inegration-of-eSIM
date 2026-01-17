import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/lpa_state.dart';
import 'ui/screens/download_profile_screen.dart';
import 'ui/screens/profile_list_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => LpaState(),
      child: MaterialApp(
        title: 'eSIM LPA',
        theme: ThemeData(
          primarySwatch: Colors.blue,
          useMaterial3: true,
        ),
        darkTheme: ThemeData.dark(useMaterial3: true),
        themeMode: ThemeMode.system,
        home: const ProfileListScreen(),
        routes: {
          '/download': (context) => const DownloadProfileScreen(),
        },
      ),
    );
  }
}
