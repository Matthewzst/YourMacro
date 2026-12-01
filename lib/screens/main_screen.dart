import 'package:flutter/material.dart';
import 'package:your_macro/main.dart';
import 'package:your_macro/screens/home_screen.dart';
import 'package:your_macro/screens/fridge_screen.dart';
import 'package:your_macro/screens/recipe_catalog_screen.dart';
import 'package:your_macro/screens/profile_screen.dart';
import 'package:your_macro/widgets/navigation_bar_bottom.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;

  final List<Widget> _screens = [
    HomeScreen(),
    FridgeScreen(),
    RecipeCatalogScreen(),
    ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context){
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: NavigationBarbottom(
        currentIndex: _selectedIndex,
        onTap: (index) {
          if(index == 4){
            Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
              MaterialPageRoute(builder: (_) => const AuthScreenController()), (route) => false,
            );
            return;
          }
          setState(() {
            _selectedIndex = index;
          });
        },
      )
    );
  }
}