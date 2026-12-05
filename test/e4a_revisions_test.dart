import 'package:flutter_test/flutter_test.dart';
import 'package:koolbase_flutter/koolbase_flutter.dart';

// E4a (claude/e4a_concurrency_contract.md, cases 17 and 18): batch update and
// delete take expectedRevision; a conflict says whether the record could be
// read, and carries no record when it could not; revisions up to 2^53 - 1
// travel exactly (the largest an int holds on the web).

const maxSafe = 9007199254740991; // 2^53 - 1

void main() {
  group('E4a revisions', () {
    test('batch update and delete send expected_revision only when asked', () {
      expect(KoolbaseBatchOp.update('r1', {'n': 1}, expectedRevision: 3).toJson(),
          {'type': 'update', 'record_id': 'r1', 'data': {'n': 1}, 'expected_revision': 3});
      expect(KoolbaseBatchOp.delete('r2', expectedRevision: 7).toJson(),
          {'type': 'delete', 'record_id': 'r2', 'expected_revision': 7});
      expect(KoolbaseBatchOp.update('r3', {'n': 2}).toJson(),
          {'type': 'update', 'record_id': 'r3', 'data': {'n': 2}});
      expect(KoolbaseBatchOp.delete('r4').toJson(),
          {'type': 'delete', 'record_id': 'r4'});
    });

    test('a withheld conflict says readable false and carries no record', () {
      final err = koolbaseDataError(409, {
        'code': 'revision_mismatch',
        'error': 'changed',
        'details': {'expected_revision': 3, 'current_revision': 5, 'readable': false},
      });
      expect(err, isA<KoolbaseRevisionMismatchException>());
      final m = err as KoolbaseRevisionMismatchException;
      expect(m.readable, false);
      expect(m.currentRecord, isNull);
      expect(m.currentRevision, 5);
    });

    test('a readable conflict carries the record; an older API leaves readable null', () {
      final a = koolbaseDataError(409, {
        'code': 'revision_mismatch',
        'error': 'changed',
        'details': {
          'expected_revision': 3,
          'current_revision': 5,
          'readable': true,
          'record': {r'$id': 'r1', 'n': 9},
        },
      }) as KoolbaseRevisionMismatchException;
      expect(a.readable, true);
      expect(a.currentRecord, {r'$id': 'r1', 'n': 9});
      final b = koolbaseDataError(409, {
        'code': 'revision_mismatch',
        'error': 'changed',
        'details': {'expected_revision': 3, 'current_revision': 5, 'record': {r'$id': 'r1'}},
      }) as KoolbaseRevisionMismatchException;
      expect(b.readable, isNull);
    });

    test('revisions up to 2^53 - 1 travel exactly', () {
      expect(KoolbaseBatchOp.update('r1', {'n': 1}, expectedRevision: maxSafe - 1).toJson()['expected_revision'],
          maxSafe - 1);
      final m = koolbaseDataError(409, {
        'code': 'revision_mismatch',
        'error': 'changed',
        'details': {'expected_revision': maxSafe - 1, 'current_revision': maxSafe, 'readable': false},
      }) as KoolbaseRevisionMismatchException;
      expect(m.currentRevision, maxSafe);
      expect(m.expectedRevision, maxSafe - 1);
    });
  });
}
