import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:your_macro/main.dart';
import 'package:your_macro/state/app_session.dart';
import 'package:your_macro/storage/local_store.dart';

class _FakeBackendClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final path = request.url.path;

    if (path == '/api/auth/login' && request.method == 'POST') {
      return _jsonResponse({
        'token': 'test-jwt-token',
        'message': 'Logowanie zakończone sukcesem.',
        'user': {
          'id': '22222222-2222-2222-2222-222222222222',
          'email': 'demo@yourmacro.pl',
          'firstName': 'Jan',
          'lastName': 'Kowalski',
          'gender': 'male',
          'birthDate': '2001-05-14',
          'heightCm': 180,
          'activityLevel': 'active',
          'currentWeightKg': 80.1,
        },
        'activeGoal': {
          'id': '99999999-9999-9999-9999-999999999999',
          'targetCalories': 2450,
          'targetProtein': 160,
          'targetCarbs': 280,
          'targetFats': 75,
          'targetWeight': 77,
          'goalType': 'loseWeight',
          'validFrom': '2026-12-07',
          'validTo': null,
        },
      });
    }

    if (path == '/api/meals/daily') {
      return _jsonResponse({
        'date': '2026-12-07',
        'goal': {
          'id': '99999999-9999-9999-9999-999999999999',
          'targetCalories': 2450,
          'targetProtein': 160,
          'targetCarbs': 280,
          'targetFats': 75,
          'goalType': 'loseWeight',
          'validFrom': '2026-12-07',
        },
        'totals': {
          'calories': 612,
          'protein': 35,
          'carbs': 80,
          'fats': 18,
        },
        'meals': [
          {
            'mealId': '10000000-0000-0000-0000-000000000001',
            'mealType': 'breakfast',
            'totals': {'calories': 612, 'protein': 35, 'carbs': 80, 'fats': 18},
            'items': [
              {
                'id': '10000000-0000-0000-0000-000000000002',
                'name': 'Owsianka białkowa',
                'unitName': 'porcja',
                'quantity': 1,
                'totalGrams': 525,
                'calories': 612,
                'protein': 35,
                'carbs': 80,
                'fats': 18,
              },
            ],
          },
          {
            'mealId': null,
            'mealType': 'lunch',
            'totals': {'calories': 0, 'protein': 0, 'carbs': 0, 'fats': 0},
            'items': [],
          },
          {
            'mealId': null,
            'mealType': 'dinner',
            'totals': {'calories': 0, 'protein': 0, 'carbs': 0, 'fats': 0},
            'items': [],
          },
          {
            'mealId': null,
            'mealType': 'snack',
            'totals': {'calories': 0, 'protein': 0, 'carbs': 0, 'fats': 0},
            'items': [],
          },
        ],
      });
    }

    if (path == '/api/meals/stats') {
      return _jsonResponse({
        'period': 'week',
        'startDate': '2026-12-01',
        'endDate': '2026-12-07',
        'targetCalories': 2200,
        'targetProtein': 140,
        'targetWeight': 77.0,
        'averageCalories': 1840,
        'averageProtein': 104,
        'daysInGoal': 5,
        'totalDays': 7,
        'currentWeightKg': 80.1,
        'startWeightKg': 81.4,
        'weightDeltaKg': -1.3,
        'caloriePoints': [
          {'label': 'Pn', 'date': '2026-12-01', 'calories': 1700, 'protein': 100},
          {'label': 'Wt', 'date': '2026-12-02', 'calories': 2100, 'protein': 115},
          {'label': 'Śr', 'date': '2026-12-03', 'calories': 1850, 'protein': 102},
          {'label': 'Cz', 'date': '2026-12-04', 'calories': 1920, 'protein': 110},
          {'label': 'Pt', 'date': '2026-12-05', 'calories': 1780, 'protein': 98},
          {'label': 'Sb', 'date': '2026-12-06', 'calories': 2020, 'protein': 112},
          {'label': 'Nd', 'date': '2026-12-07', 'calories': 1510, 'protein': 91},
        ],
        'weightPoints': [
          {'id': 'w1', 'weightKg': 81.4, 'loggedAt': '2026-11-23'},
          {'id': 'w2', 'weightKg': 80.7, 'loggedAt': '2026-11-30'},
          {'id': 'w3', 'weightKg': 80.1, 'loggedAt': '2026-12-07'},
        ],
      });
    }

    if (path == '/api/foods') {
      return _jsonResponse([
        {
          'id': '30000000-0000-0000-0000-000000000007',
          'name': 'Banan',
          'brand': 'Katalog',
          'caloriesPer100g': 89,
          'proteinPer100g': 1.1,
          'carbsPer100g': 22.8,
          'fatsPer100g': 0.3,
          'isVerified': true,
          'servingUnits': [],
        },
      ]);
    }

    if (path == '/api/fridge') {
      return _jsonResponse([
        {
          'id': '30000000-0000-0000-0000-000000000099',
          'foodItemId': '30000000-0000-0000-0000-000000000001',
          'foodName': 'Pierś z kurczaka',
          'brand': 'Katalog',
          'amountGrams': 450,
          'caloriesPer100g': 99,
          'proteinPer100g': 21.5,
          'carbsPer100g': 0,
          'fatsPer100g': 1.3,
        },
      ]);
    }

    if (path == '/api/recipes') {
      return _jsonResponse([
        {
          'id': '40000000-0000-0000-0000-000000000002',
          'userId': '11111111-1111-1111-1111-111111111111',
          'isOwn': false,
          'name': 'Kurczak z ryżem',
          'servingsCount': 1,
          'caloriesPerServing': 510,
          'proteinPerServing': 48,
          'carbsPerServing': 62,
          'fatsPerServing': 9,
          'totalCalories': 510,
          'totalProtein': 48,
          'totalCarbs': 62,
          'totalFats': 9,
          'availableIngredientsCount': 2,
          'totalIngredientsCount': 2,
          'fridgeMatchPercent': 100,
          'canCookFromFridge': true,
          'ingredients': [],
          'missingIngredients': [],
        },
      ]);
    }

    if (path == '/api/foods/openfoodfacts/search') {
      return _jsonResponse([
        {
          'barcode': '3017620422003',
          'name': 'Nutella Krem orzechowy',
          'brand': 'Ferrero',
          'caloriesPer100g': 539,
          'proteinPer100g': 6.3,
          'carbsPer100g': 57.5,
          'fatsPer100g': 30.9,
          'fiberPer100g': 3.4,
          'sugarPer100g': 56.3,
          'servingSizeLabel': '15 g',
          'servingQuantityGrams': 15,
          'existingFoodItemId': null,
        },
      ]);
    }

    if (path == '/api/foods/openfoodfacts/import' && request.method == 'POST') {
      return _jsonResponse({
        'id': '30000000-0000-0000-0000-000000000777',
        'name': 'Nutella Krem orzechowy',
        'brand': 'Ferrero',
        'barcode': '3017620422003',
        'caloriesPer100g': 539,
        'proteinPer100g': 6.3,
        'carbsPer100g': 57.5,
        'fatsPer100g': 30.9,
        'isVerified': true,
        'servingUnits': [
          {
            'id': '30000000-0000-0000-0000-000000000778',
            'unitName': 'porcja',
            'gramsEquivalent': 15,
          },
        ],
      });
    }

    if (path == '/api/profile') {
      return _jsonResponse({
        'user': {
          'id': '22222222-2222-2222-2222-222222222222',
          'email': 'demo@yourmacro.pl',
          'firstName': 'Jan',
          'lastName': 'Kowalski',
          'gender': 'male',
          'heightCm': 180,
          'activityLevel': 'active',
          'currentWeightKg': 80.1,
        },
        'activeGoal': {
          'id': '99999999-9999-9999-9999-999999999999',
          'targetCalories': 2450,
          'targetProtein': 160,
          'targetCarbs': 280,
          'targetFats': 75,
          'goalType': 'loseWeight',
          'validFrom': '2026-12-07',
        },
        'weightHistory': [
          {'id': 'w1', 'weightKg': 80.1, 'loggedAt': '2026-12-07'},
        ],
      });
    }

    return _jsonResponse({'status': 'ok'});
  }

  http.StreamedResponse _jsonResponse(Object body, {int statusCode = 200}) {
    final bytes = utf8.encode(jsonEncode(body));
    return http.StreamedResponse(
      Stream.value(bytes),
      statusCode,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  }
}

void main() {
  testWidgets('Auth screen toggles Dark/Light theme and switches to registration', (
    WidgetTester tester,
  ) async {
    final session = AppSession(
      store: InMemoryLocalStore(),
      httpClient: _FakeBackendClient(),
    );
    await session.initialize();

    await tester.pumpWidget(YourMacroApp(session: session));
    await tester.pumpAndSettle();

    expect(find.text('Zaloguj się'), findsOneWidget);
    expect(session.isDarkMode, isTrue);

    await tester.tap(find.byTooltip('Przełącz na jasny motyw'));
    await tester.pumpAndSettle();
    expect(session.isDarkMode, isFalse);

    final registerToggle = find.textContaining(
      'Zarejestruj się',
      findRichText: true,
    );
    await tester.ensureVisible(registerToggle);
    await tester.pumpAndSettle();
    await tester.tap(registerToggle);
    await tester.pumpAndSettle();

    expect(find.text('Imię'), findsOneWidget);
    expect(find.text('Nazwisko'), findsOneWidget);
  });

  testWidgets('Demo login navigates across Home, Diary, Add Meal, Stats, Profile, and Open Food Facts', (
    WidgetTester tester,
  ) async {
    final session = AppSession(
      store: InMemoryLocalStore(),
      httpClient: _FakeBackendClient(),
    );
    await session.initialize();

    await tester.pumpWidget(YourMacroApp(session: session));
    await tester.pumpAndSettle();

    final textFields = find.byType(TextField);
    await tester.enterText(textFields.at(0), 'demo@yourmacro.pl');
    await tester.enterText(textFields.at(1), 'Demo123!');
    await tester.pump();

    final loginBtn = find.text('Zaloguj');
    await tester.ensureVisible(loginBtn);
    await tester.tap(loginBtn);
    await tester.pumpAndSettle();

    // 1. Główny (Home)
    expect(find.text('Cześć, Jan!'), findsOneWidget);
    expect(find.text('Twój bilans dzisiaj'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Owsianka białkowa'), 200);
    expect(find.text('Owsianka białkowa'), findsOneWidget);

    // 2. Zakładka Dziennik (placeholder) + Dodaj posiłek (z Open Food Facts) + Profil
    await tester.tap(find.text('Dziennik'));
    await tester.pumpAndSettle();
    expect(
      find.text('Szczegółowy widok posiłków pojawi się wkrótce.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Dodaj'));
    await tester.pumpAndSettle();
    expect(find.text('Dodaj posiłek'), findsOneWidget);
    expect(find.text('Open Food Facts'), findsOneWidget);

    await tester.tap(find.text('Open Food Facts'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Nutella');
    await tester.pump();
    await tester.tap(find.textContaining('Szukaj „Nutella”'));
    await tester.pumpAndSettle();
    expect(find.text('Nutella Krem orzechowy'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Postępy'));
    await tester.pumpAndSettle();
    expect(
      find.text('Wykresy postępów i wagi pojawią się wkrótce.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil i cele'), findsOneWidget);
    expect(find.text('Jan Kowalski'), findsOneWidget);
    expect(find.text('Ciemny motyw'), findsOneWidget);
  });
}
