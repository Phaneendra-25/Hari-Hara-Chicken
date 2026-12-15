import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'splash_screen.dart';

import 'admin_screen.dart';
import 'cart_state.dart';
import 'firebase_options.dart'; // created by `flutterfire configure`
import 'home_screen.dart';
import 'login_screen.dart';
import 'models.dart';
import 'offers_screen.dart';
import 'orders_screen.dart';
import 'staff_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(ChangeNotifierProvider(create: (_) => CartState(), child: const App()));
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Hari Hara Fresh Chicken',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: brand),
        scaffoldBackgroundColor: const Color(0xFFFFF8F3),
        textTheme: GoogleFonts.poppinsTextTheme(),
        appBarTheme: AppBarTheme(
          backgroundColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          foregroundColor: Colors.black87,
          titleTextStyle: GoogleFonts.poppins(
              fontSize: 20, fontWeight: FontWeight.w600, color: Colors.black87),
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: brand.withOpacity(0.15),
          labelTextStyle: WidgetStatePropertyAll(
              GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500)),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
            home: SplashScreen(
        child: StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (c, s) {
            if (s.connectionState == ConnectionState.waiting) {
              return const Scaffold(body: Center(child: CircularProgressIndicator()));
            }
            return s.data == null ? const LoginScreen() : const Shell();
          },
        ),
      ),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _setupPush();
  }

  Future<void> _setupPush() async {
    if (kIsWeb) return;
    try {
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission();
      await fm.subscribeToTopic('offers'); // daily offers go to this topic
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (c, s) {
        final role = s.data?.data()?['role'];
        final isAdmin = role == 'admin';
        final staff = isAdmin || role == 'agent';
        final pages = <Widget>[
          const HomeScreen(),
          const OffersScreen(),
          const OrdersScreen(),
          if (staff) const StaffScreen(),
          if (isAdmin) const AdminScreen(),
        ];
        if (tab >= pages.length) tab = 0;
        return Scaffold(
          body: pages[tab],
          bottomNavigationBar: NavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (i) => setState(() => tab = i),
            destinations: [
              const NavigationDestination(icon: Icon(Icons.storefront), label: 'Shop'),
              const NavigationDestination(icon: Icon(Icons.local_offer), label: 'Offers'),
              const NavigationDestination(icon: Icon(Icons.receipt_long), label: 'My Orders'),
              if (staff)
                const NavigationDestination(icon: Icon(Icons.delivery_dining), label: 'Delivery'),
              if (isAdmin)
                const NavigationDestination(icon: Icon(Icons.admin_panel_settings), label: 'Admin'),
            ],
          ),
        );
      },
    );
  }
}