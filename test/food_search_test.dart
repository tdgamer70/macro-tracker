import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:macro_tracker/data/app_database.dart';
import 'package:macro_tracker/data/food_repository.dart';
import 'package:macro_tracker/models/diary.dart';
import 'package:macro_tracker/models/food.dart';
import 'package:macro_tracker/services/food_ranker.dart';
import 'package:macro_tracker/services/off_api.dart';
import 'package:macro_tracker/services/usda_api.dart';
import 'package:macro_tracker/ui/search/food_search_screen.dart';
import 'package:provider/provider.dart';

FoodCandidate item(String name,
        {String? brand,
        double kcal = 400,
        int scans = 0,
        bool generic = false,
        bool typical = false,
        bool local = false,
        bool mine = false}) =>
    FoodCandidate(
      Food(
        source: generic ? 'usda' : 'off',
        sourceId: '$name|$brand|$kcal',
        name: name,
        brand: brand,
        per100g: Nutrients(kcal: kcal, protein: 0, carbs: kcal / 4, fat: 0),
      ),
      scans: scans,
      generic: generic,
      typical: typical,
      local: local,
      mine: mine,
    );

List<String> names(String query, List<FoodCandidate> from) =>
    [for (final f in rankFoods(query, from)) f.name];

http.Response json(Object body) =>
    http.Response.bytes(utf8.encode(jsonEncode(body)), 200);

Map<String, Object?> usdaFood(String name,
        {String type = 'Branded',
        String? brand,
        double? kcal = 400,
        Object? size,
        String? unit,
        String? household,
        List<Object>? measures}) =>
    {
      'fdcId': name.hashCode,
      'description': name,
      'dataType': type,
      'brandName': brand,
      'servingSize': size,
      'servingSizeUnit': unit,
      'householdServingFullText': household,
      'foodMeasures': measures,
      'foodNutrients': [
        if (kcal != null) {'nutrientNumber': '208', 'value': kcal},
        {'nutrientNumber': '205', 'value': (kcal ?? 400) / 4},
      ],
    };

/// A favorites/recents-free repository, so these tests need no database.
class _Repo extends FoodRepository {
  _Repo({super.usda, super.off}) : super(db: AppDatabase.forProfile(1));

  @override
  Future<List<Food>> favorites({int limit = 50}) async => [];
  @override
  Future<List<Food>> recents({int limit = 25}) async => [];
}

/// Answers each search only when the test says so.
class _SlowRepo extends _Repo {
  final answers = <String, Completer<List<Food>>>{};

  @override
  Future<List<Food>> search(String query) =>
      (answers[query] = Completer()).future;
}

void main() {
  group('ranking', () {
    test('"oreo" gives the cookie, not things flavored like it', () {
      final found = names('oreo', [
        item("McDONALD'S, McFLURRY with OREO cookies", kcal: 190),
        item('Oreo Cheesecake', brand: "Junior's", kcal: 370),
        item('Oreo Coffee Creamer', brand: 'International Delight', kcal: 230),
        item('Milka Oreo', brand: 'Milka', kcal: 559, scans: 113),
        item('OREO', brand: 'Oreo', kcal: 471, scans: 29, local: true),
      ]);
      expect(found.first, 'OREO');
    });

    test('plain foods come before products and dishes', () {
      expect(
          names('banana', [
            item('Banana', brand: "Better'n Peanut Butter", kcal: 312),
            item('Banana chips', generic: true, kcal: 519),
            item('Banana, baked', generic: true, kcal: 161),
            item('Banana, raw', generic: true, kcal: 97),
          ]).first,
          'Banana, raw');
      expect(
          names('salmon', [
            item('Salmon salad', generic: true, kcal: 213),
            item('Salmon Jerky', brand: 'New Seasons', kcal: 321),
            item('Fish, salmon, raw', generic: true, kcal: 188),
          ]).first,
          'Fish, salmon, raw');
      expect(
          names('whopper', [
            item('Whoppers', brand: 'Hershey', kcal: 463, scans: 3),
            item('Whopper (Burger King)', generic: true, kcal: 226),
          ]).first,
          'Whopper (Burger King)');
    });

    test('results without the searched words are dropped', () {
      expect(
          names('pop tart', [
            item('Cherry juice, tart', generic: true),
            item('Poptarts Strawberry', brand: 'Kelloggs'),
          ]),
          ['Poptarts Strawberry']);
    });

    test('plurals, apostrophes, accents, typos and half-typed words match', () {
      expect(names('reeses', [item("Reese's")]), isNotEmpty);
      expect(names('strawberry', [item('Strawberries')]), isNotEmpty);
      expect(names('creme brulee', [item('Crème brûlée')]), isNotEmpty);
      expect(names('choclate', [item('Chocolate')]), isNotEmpty);
      expect(names('chicken bre', [item('Chicken breast')]), isNotEmpty);
    });

    test('a listing whose calories disagree with the rest is not first', () {
      final ranked = rankFoods('red bull', [
        item('Red Bull', brand: 'Red Bull', kcal: 3, scans: 150),
        item('Red Bull', brand: 'Red Bull', kcal: 46, scans: 10),
        item('Red Bull 250ml', brand: 'Red Bull', kcal: 46, scans: 5),
      ]);
      expect(ranked.first.per100g.kcal, 46);
    });

    test('repeat listings are merged, different foods are not', () {
      expect(
          names('oreo', [
            item('Oreo', kcal: 471),
            item('OREO Original 154g', kcal: 472),
            item('Oreo', kcal: 480),
          ]),
          hasLength(1));
      expect(
          names('milk', [
            item('1% Milk', kcal: 42),
            item('2% Milk', kcal: 46),
          ]),
          hasLength(2));
    });

    test('foods already used by this profile come first', () {
      expect(
          names('greek yogurt', [
            item('Yogurt, Greek, plain', generic: true, kcal: 94),
            item('Greek Yogurt Vanilla', brand: 'Chobani', kcal: 80, mine: true),
          ]).first,
          'Greek Yogurt Vanilla');
    });
  });

  group('sources', () {
    test('USDA: labels, portions and names are cleaned up', () async {
      final api = UsdaApi(
          client: MockClient((_) async => json({
                'foods': [
                  usdaFood('OREO CONES, OREO',
                      brand: 'OREO', size: 13, unit: 'MG', household: '1 CONE'),
                  usdaFood('WHOLE MILK',
                      size: 240, unit: 'MLT', household: '8 OZA'),
                  usdaFood('Banana, NFS', type: 'Survey (FNDDS)', measures: [
                    {'disseminationText': 'Quantity not specified', 'gramWeight': 126},
                    {'disseminationText': '1 banana', 'gramWeight': 126},
                  ]),
                  usdaFood('No calories listed', kcal: null),
                  usdaFood('Water, tap', kcal: 0),
                ]
              })));
      final foods = [for (final c in await api.searchBranded('x')) c.food];
      expect([for (final f in foods) f.name],
          ['Oreo Cones', 'Whole Milk', 'Banana', 'Water, tap']);
      expect(foods[0].servings.last.label, '1 cone (13 g)');
      expect(foods[1].servings.last.label, '8 fl oz (240 mL)');
      expect(foods[2].servings.skip(2).map((s) => s.label),
          ['1 banana (126 g)']);
    });

    test('Open Food Facts: both brand formats, servings and operators', () async {
      late Uri asked;
      final api = OffApi(client: MockClient((r) async {
        asked = r.url;
        return json({
          'hits': [
            {
              'code': '0044000060237',
              'product_name': 'OREO ORIGINAL',
              'brands': ['xx:reese-s'],
              'serving_size': '3 Cookies (34 g)',
              'unique_scans_n': 29,
              'nutriments': {'energy-kcal_100g': 471},
            },
            {'code': '1', 'product_name': 'No nutrition', 'nutriments': {}},
          ]
        });
      }));
      final found = (await api.search('oreo: (original)')).single;
      expect(found.food.name, 'Oreo Original');
      expect(found.food.brand, "Reese's");
      expect(found.food.servings.last.label, '3 cookies (34 g)');
      expect((found.scans, found.local), (29, true));
      expect(asked.queryParameters['q'], isNot(matches(r'[:()]')));
    });

    test('one source down still gives results; all down is an error', () async {
      final down = MockClient((_) async => http.Response('', 503));
      final up = MockClient((_) async => json({
            'foods': [usdaFood('Oreo')]
          }));
      final partly =
          _Repo(usda: UsdaApi(client: up), off: OffApi(client: down));
      expect(await partly.search('oreo'), hasLength(1));
      final dead =
          _Repo(usda: UsdaApi(client: down), off: OffApi(client: down));
      await expectLater(dead.search('oreo'), throwsException);
    });
  });

  testWidgets('a slow earlier search cannot replace newer results',
      (tester) async {
    final repo = _SlowRepo();
    await tester.pumpWidget(Provider<FoodRepository>.value(
      value: repo,
      child: const MaterialApp(home: FoodSearchScreen(meal: MealType.lunch)),
    ));
    const wait = Duration(milliseconds: 450);
    await tester.enterText(find.byType(TextField), 'ore');
    await tester.pump(wait);
    await tester.enterText(find.byType(TextField), 'oreo');
    await tester.pump(wait);

    repo.answers['oreo']!.complete([item('Oreo Cookie').food]);
    await tester.pump();
    repo.answers['ore']!.complete([item('Oregano').food]);
    await tester.pump();

    expect(find.text('Oreo Cookie'), findsOneWidget);
    expect(find.text('Oregano'), findsNothing);
  });
}
