// C5: exact totals and the weighted sum. The API answers every value as a
// decimal string beside the number, and sum_product adds up the product of
// two fields. The SDK hands the strings through untouched.
import 'package:flutter_test/flutter_test.dart';
import 'package:koolbase_flutter/src/database/aggregate.dart';

void main() {
  test('a sum_product sends its second field and scale', () {
    expect(
      const KoolbaseMeasure.sumProduct('amount', 'probability',
              as: 'weighted', byScale: 100)
          .toJson(),
      {
        'field': 'amount',
        'aggregate': 'sum_product',
        'by': 'probability',
        'by_scale': 100,
        'as': 'weighted',
      },
    );
    // No scale, none sent; and no other measure gains a key.
    expect(
      const KoolbaseMeasure.sumProduct('amount', 'p', as: 'w').toJson(),
      {'field': 'amount', 'aggregate': 'sum_product', 'by': 'p', 'as': 'w'},
    );
    expect(const KoolbaseMeasure.sum('amount', as: 't').toJson(),
        {'field': 'amount', 'aggregate': 'sum', 'as': 't'});
  });

  test('exact decimals come through as strings, with the same nulls', () {
    final r = KoolbaseAggregateResult.fromJson({
      'groups': [
        {
          'category': '',
          'values': {'total': 0.3, 'weighted': null},
          'exact': {'total': '0.30', 'weighted': null},
        },
      ],
      'matched': 3,
      'accounting': {
        'weighted': {
          'counted': 0,
          'skipped': 3,
          'skipped_reason': 'missing',
          'skipped_by_field': {'amount': 0, 'probability': 3},
        },
      },
    });
    final g = r.groups.single;
    expect(g.exact['total'], '0.30');
    expect(g.exact['weighted'], isNull);
    expect(g.exact.containsKey('weighted'), isTrue);
    expect(g.values['total'], 0.3);
    expect(r.accounting['weighted']!.skippedByField,
        {'amount': 0, 'probability': 3});
  });

  test('an API from before exact totals: exact is empty, values as ever', () {
    final r = KoolbaseAggregateResult.fromJson({
      'groups': [
        {
          'category': '',
          'values': {'n': 4},
        },
      ],
      'matched': 4,
      'accounting': {
        'n': {'counted': 4, 'skipped': 0},
      },
    });
    expect(r.groups.single.exact, isEmpty);
    expect(r.groups.single.values['n'], 4);
    expect(r.accounting['n']!.skippedByField, isNull);
  });
}
