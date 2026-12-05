// C7: a field compared with another field of the same record. The builder
// writes exactly the value the API parses; the server decides what fits.
import 'package:flutter_test/flutter_test.dart';
import 'package:koolbase_flutter/koolbase_flutter.dart';

void main() {
  test('KbValue.field writes the field value', () {
    expect(
      const KbField('stock').lt(KbValue.field('reorder_level')).toJson(),
      {
        'field': 'stock',
        'operator': 'lt',
        'value': {'kind': 'field', 'field': 'reorder_level'},
      },
    );
    expect(
      const KbField('delivered_at')
          .onOrBefore(KbValue.field('order_id.due_date'))
          .toJson(),
      {
        'field': 'delivered_at',
        'operator': 'on_or_before',
        'value': {'kind': 'field', 'field': 'order_id.due_date'},
      },
    );
    expect(
      const KbField('reviewer').neq(KbValue.field('created_by')).toJson(),
      {
        'field': 'reviewer',
        'operator': 'neq',
        'value': {'kind': 'field', 'field': 'created_by'},
      },
    );
  });

  test('it is not the same query as the field against a text', () {
    final byField = const KbField('status').eq(KbValue.field('was')).toJson();
    final byText = const KbField('status').eq('was').toJson();
    expect(byField, isNot(equals(byText)));
  });
}
