import 'package:flutter/material.dart';
import 'package:your_macro/theme/app_theme.dart';

class RecipeCatalogScreen extends StatelessWidget{
  const RecipeCatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Recipe'),
        backgroundColor: AppColors.primeColor,
      ),
      body: Center(
        child: Text('This is the Recipe Screen'),
      ),
    );
  }
}