import 'package:flutter/material.dart';
import 'package:your_macro/theme/app_theme.dart';

class ProfileScreen extends StatelessWidget{
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Profile'),
        backgroundColor: AppColors.primeColor,
      ),
      body: Center(
        child: Text('This is the Profile Screen'),
      ),
    );
  }
}