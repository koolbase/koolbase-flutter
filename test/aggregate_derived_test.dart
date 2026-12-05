// C6: derived values and comparison with the previous period. The server
// does the arithmetic and the calendar; the SDK sends the request and hands
// the answer through.
import 'package:flutter_test/flutter_test.dart';
import 'package:koolbase_flutter/src/database/aggregate.dart';

void main() {
  test('derived values and a comparison are sent as the API reads them', () {
    final body = KoolbaseAggregate(
      collection: 'sales',
      measures: const [KoolbaseMeasure.sum('amount', as: 'revenue')],
      derived: const [
        KoolbaseDerived.shareOfTotal('revenue', as: 'share'),
        KoolbaseDerived.changeFromPrevious('revenue', as: 'growth'),
        KoolbaseDerived.ratio('revenue', 'revenue', as: 'r', aPrevious: true),
      ],
      compare: KoolbaseCompare.lastDays('paid_at', 7, timezone: 'Africa/Accra'),
    ).toJson();
    expect(body['derived'], [
      {'as': 'share', 'op': 'share_of_total', 'a': 'revenue'},
      {
        'as': 'growth',
        'op': 'percent_change',
        'a': 'revenue',
        'b': {'measure': 'revenue', 'period': 'previous'},
      },
      {
        'as': 'r',
        'op': 'ratio',
        'a': {'measure': 'revenue', 'period': 'previous'},
        'b': 'revenue',
      },
    ]);
    expect(body['compare'], {
      'field': 'paid_at',
      'period': {'last_days': 7},
      'timezone': 'Africa/Accra',
    });
  });

  test('a calendar period is its name; a range its two ends', () {
    expect(
      const KoolbaseCompare.month('created_at', timezone: 'Africa/Accra').toJson(),
      {'field': 'created_at', 'period': 'month', 'timezone': 'Africa/Accra'},
    );
    expect(
      KoolbaseCompare.range('paid_at', '2026-11-01', '2026-11-10',
              timezone: 'Africa/Accra')
          .toJson()['period'],
      {'from': '2026-11-01', 'to': '2026-11-10'},
    );
  });

  test('neither key is sent when absent', () {
    final body = const KoolbaseAggregate(
      collection: 'sales',
      measures: [KoolbaseMeasure.count(as: 'n')],
    ).toJson();
    expect(body.containsKey('derived'), isFalse);
    expect(body.containsKey('compare'), isFalse);
  });

  test('the previous window, the derived values and what was compared', () {
    final r = KoolbaseAggregateResult.fromJson({
      'groups': [
        {
          'category': '',
          'values': {'revenue': 150},
          'exact': {'revenue': '150'},
          'previous': {
            'values': {'revenue': 100},
            'exact': {'revenue': '100'},
          },
          'derived': {
            'growth': {'value': '0.5'},
            'fresh': {'value': null, 'reason': 'new'},
          },
        },
      ],
      'matched': 2,
      'accounting': {
        'revenue': {'counted': 2, 'skipped': 0},
      },
      'periods': {
        'current': {'from': '2026-12-01T00:00:00Z', 'to': '2026-12-05T15:30:00Z'},
        'previous': {'from': '2026-11-01T00:00:00Z', 'to': '2026-11-05T15:30:00Z'},
        'partial': true,
      },
      'previous_matched': 2,
      'previous_accounting': {
        'revenue': {'counted': 1, 'skipped': 1, 'skipped_reason': 'missing'},
      },
      'has_prior_data': true,
    });
    final g = r.groups.single;
    expect(g.previousExact!['revenue'], '100');
    expect(g.previousValues!['revenue'], 100);
    expect(g.derived['growth']!.value, '0.5');
    expect(g.derived['growth']!.reason, isNull);
    expect(g.derived['fresh']!.value, isNull);
    expect(g.derived['fresh']!.reason, 'new');
    expect(r.periods!.partial, isTrue);
    expect(r.periods!.previousTo, DateTime.utc(2026, 11, 5, 15, 30));
    expect(r.previousMatched, 2);
    expect(r.previousAccounting!['revenue']!.skippedReason, 'missing');
    expect(r.hasPriorData, isTrue);
  });

  test('without a comparison, none of its parts appear', () {
    final r = KoolbaseAggregateResult.fromJson({
      'groups': [
        {
          'category': '',
          'values': {'n': 4},
          'exact': {'n': '4'},
        },
      ],
      'matched': 4,
      'accounting': <String, dynamic>{},
    });
    expect(r.groups.single.previousExact, isNull);
    expect(r.groups.single.derived, isEmpty);
    expect(r.periods, isNull);
    expect(r.hasPriorData, isNull);
  });
}
