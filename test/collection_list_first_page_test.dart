import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:koolbase_flutter/koolbase_flutter.dart';

import 'support/fake_query.dart';

/// firstPageOnly (#48 R3): the first page, and no Load more -- while a list
/// without it offers the next page.

KoolbaseCollectionController _controller() {
  final refresh = StreamController<QueryResult>.broadcast();
  addTearDown(refresh.close);
  return KoolbaseCollectionController(
    collection: 'expenses',
    baseQuery: () => FakeQuery(
      // Two of ten: there is a next page.
      onGet: () async => QueryResult(
        records: [fakeRecord('a'), fakeRecord('b')],
        total: 10,
        isFromCache: false,
      ),
      refreshController: refresh,
    ),
  );
}

Widget _list(KoolbaseCollectionController c,
        {required bool firstPageOnly, bool page = false}) =>
    MaterialApp(
      home: Scaffold(
        body: page
            ? SingleChildScrollView(
                child: KoolbaseCollectionList(
                  collection: 'expenses',
                  controller: c,
                  scrollsWithPage: true,
                  firstPageOnly: firstPageOnly,
                  itemBuilder: (context, r) => Text(r.data['title'] as String),
                ),
              )
            : SizedBox(
                height: 400,
                child: KoolbaseCollectionList(
                  collection: 'expenses',
                  controller: c,
                  firstPageOnly: firstPageOnly,
                  itemBuilder: (context, r) => Text(r.data['title'] as String),
                ),
              ),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('without it: the rows, then Load more', (tester) async {
    await tester.pumpWidget(_list(_controller(), firstPageOnly: false, page: true));
    await _settle(tester);
    expect(find.text('a'), findsOneWidget);
    expect(find.text('Load more'), findsOneWidget);
  });

  for (final page in [false, true]) {
    testWidgets('first page only (${page ? 'in a scrolling page' : 'scrolling '
        'by itself'}): the rows, no Load more', (tester) async {
      await tester.pumpWidget(_list(_controller(), firstPageOnly: true, page: page));
      await _settle(tester);
      expect(find.text('a'), findsOneWidget);
      expect(find.text('b'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
    });
  }
}
