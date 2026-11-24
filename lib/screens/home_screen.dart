import 'package:flutter/material.dart';
import 'package:your_macro/theme/app_theme.dart';

class HomeScreen extends StatelessWidget{
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Your Macro'),
        backgroundColor: AppColors.primeColor,
      ),
      body: Center(
        child: Text('This is the Home Screen'),
      ),
    );
  }
}