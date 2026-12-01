import 'package:flutter/material.dart';

class NavigationBarbottom extends StatelessWidget{
  final int currentIndex;
  final ValueChanged<int> onTap;

  const NavigationBarbottom({super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context){
    return BottomNavigationBar(
      type: BottomNavigationBarType.fixed,
      currentIndex: currentIndex,
      onTap: onTap,
      items: const [
        BottomNavigationBarItem(
          icon: Icon(Icons.home),
          label: 'Home',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.kitchen),
          label: 'Fridge',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.book),
          label: 'Recipe'
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person),
          label: 'Profile',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.logout),
          label: 'logout',
        ),
      ],
    );
  }
}