import 'package:flutter_test/flutter_test.dart';
import 'package:koolbase_flutter/koolbase_flutter.dart';

// E4a part 2 (claude/e4a_idempotency_contract.md): what a keyed mutate
// returns, a first run or a replay, read from the server's answer.

void main() {
  group('E4a idempotency', () {
    test('a first run carries its results', () {
      final r = KoolbaseMutationResult.fromJson({
        'results': [
          {'type': 'delete', 'deleted': true},
        ],
      });
      expect(r.replayed, false);
      expect(r.results, hasLength(1));
      expect(r.results!.first.deleted, true);
      expect(r.outcome, isNull);
    });

    test('a replay keeps the original outcome apart from the current record', () {
      final r = KoolbaseMutationResult.fromJson({
        'replayed': true,
        'outcome': [
          {
            'type': 'update',
            'collection': 'events',
            'id': 'r1',
            'revision_before': 1,
            'revision_after': 2,
            'record': {r'$id': 'r1', 'title': 'Mine'},
          },
        ],
        'current': [
          {r'$id': 'r1', r'$revision': 3, 'title': 'Theirs'},
        ],
      });
      expect(r.replayed, true);
      expect(r.results, isNull);
      final o = r.outcome!.single;
      expect(o.revisionBefore, 1);
      expect(o.revisionAfter, 2);
      expect(o.record!['title'], 'Mine');
      expect(r.current!.single!['title'], 'Theirs');
      expect(r.valuesOmitted, false);
    });

    test('a record the caller can no longer read replays without values', () {
      final r = KoolbaseMutationResult.fromJson({
        'replayed': true,
        'outcome': [
          {'type': 'insert', 'id': 'r1', 'revision_after': 1, 'record': {r'$id': 'r1', 'readable': false}},
        ],
        'current': [null],
      });
      expect(r.outcome!.single.record, {r'$id': 'r1', 'readable': false});
      expect(r.current!.single, isNull);
    });

    test('a compacted key says its values were omitted', () {
      final r = KoolbaseMutationResult.fromJson({
        'replayed': true,
        'outcome': [
          {'type': 'insert', 'id': 'r1', 'revision_after': 1},
        ],
        'current': [null],
        'values_omitted': true,
      });
      expect(r.valuesOmitted, true);
      expect(r.outcome!.single.record, isNull);
    });
  });
}
