import 'dart:convert';

import 'package:flutter/foundation.dart';

class KoolbaseCollection {
  final String id;
  final String projectId;
  final String name;
  final String readRule;
  final String writeRule;
  final String deleteRule;
  final DateTime createdAt;
  const KoolbaseCollection({
    required this.id,
    required this.projectId,
    required this.name,
    required this.readRule,
    required this.writeRule,
    required this.deleteRule,
    required this.createdAt,
  });
  factory KoolbaseCollection.fromJson(Map<String, dynamic> json) {
    return KoolbaseCollection(
      id: json['id'] as String,
      projectId: json['project_id'] as String,
      name: json['name'] as String,
      readRule: json['read_rule'] as String,
      writeRule: json['write_rule'] as String,
      deleteRule: json['delete_rule'] as String,
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class KoolbaseRecord {
  final String id;
  final String? collection;
  final String? createdBy;
  final Map<String, dynamic> data;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// The record's revision, advanced by the server on every write.
  ///
  /// Pass it back on an update or delete to make the write conditional: it
  /// applies only if nothing else has touched the record since — the
  /// difference between overwriting someone else's change and being told
  /// about it.
  ///
  /// Null for records from a server that predates revisions, and for records
  /// cached before this SDK version.
  final int? revision;
  const KoolbaseRecord({
    required this.id,
    this.collection,
    this.createdBy,
    required this.data,
    required this.createdAt,
    required this.updatedAt,
    this.revision,
  });

  /// Direct field access: `record['email']` == `record.data['email']`.
  dynamic operator [](String key) => data[key];
  factory KoolbaseRecord.fromJson(Map<String, dynamic> json) {
    final fields = <String, dynamic>{};
    for (final entry in json.entries) {
      if (!entry.key.startsWith(r'$')) {
        fields[entry.key] = entry.value;
      }
    }
    return KoolbaseRecord(
      id: json[r'$id'] as String,
      collection: json[r'$collection'] as String?,
      createdBy: json[r'$createdBy'] as String?,
      data: fields,
      createdAt: DateTime.parse(json[r'$createdAt'] as String),
      updatedAt: DateTime.parse(json[r'$updatedAt'] as String),
      revision: (json[r'$revision'] as num?)?.toInt(),
    );
  }
  Map<String, dynamic> toJson() => {
        r'$id': id,
        if (collection != null) r'$collection': collection,
        if (createdBy != null) r'$createdBy': createdBy,
        r'$createdAt': createdAt.toIso8601String(),
        r'$updatedAt': updatedAt.toIso8601String(),
        if (revision != null) r'$revision': revision,
        ...data,
      };
}

class QueryResult {
  final List<KoolbaseRecord> records;
  final int total;
  final bool isFromCache;
  const QueryResult({
    required this.records,
    required this.total,
    this.isFromCache = false,
  });
}

/// Result of an upsert: the resulting [record], and whether it was newly
/// [created] (true) or an existing record was updated (false).
class KoolbaseUpsertResult {
  final KoolbaseRecord record;
  final bool created;
  const KoolbaseUpsertResult({
    required this.record,
    required this.created,
  });
}

/// One operation in an atomic [KoolbaseDatabaseClient.batch].
///
/// Construct with the factory for the op you want — insert/update/delete/upsert.
class KoolbaseBatchOp {
  final String type;
  final String? collection;
  final String? recordId;
  final Map<String, dynamic>? data;
  final Map<String, dynamic>? match;

  /// Update and delete: conditional when set -- the op applies only if the
  /// record still carries this revision, and a mismatch rolls back the whole
  /// batch with [KoolbaseRevisionMismatchException].
  final int? expectedRevision;

  const KoolbaseBatchOp._({
    required this.type,
    this.collection,
    this.recordId,
    this.data,
    this.match,
    this.expectedRevision,
  });

  /// Insert a new record into [collection].
  factory KoolbaseBatchOp.insert(
          String collection, Map<String, dynamic> data) =>
      KoolbaseBatchOp._(type: 'insert', collection: collection, data: data);

  /// Update the record identified by [recordId] with [data]; conditional
  /// when [expectedRevision] is given.
  factory KoolbaseBatchOp.update(String recordId, Map<String, dynamic> data,
          {int? expectedRevision}) =>
      KoolbaseBatchOp._(
          type: 'update',
          recordId: recordId,
          data: data,
          expectedRevision: expectedRevision);

  /// Delete the record identified by [recordId]; conditional when
  /// [expectedRevision] is given (needs the API with conditional batch
  /// deletes).
  factory KoolbaseBatchOp.delete(String recordId, {int? expectedRevision}) =>
      KoolbaseBatchOp._(
          type: 'delete', recordId: recordId, expectedRevision: expectedRevision);

  /// Insert into [collection], or update the existing record matching [match].
  factory KoolbaseBatchOp.upsert(
    String collection, {
    required Map<String, dynamic> match,
    required Map<String, dynamic> data,
  }) =>
      KoolbaseBatchOp._(
          type: 'upsert', collection: collection, match: match, data: data);

  Map<String, dynamic> toJson() => {
        'type': type,
        if (collection != null) 'collection': collection,
        if (recordId != null) 'record_id': recordId,
        if (data != null) 'data': data,
        if (match != null) 'match': match,
        if (expectedRevision != null) 'expected_revision': expectedRevision,
      };
}

/// The result of one operation in a [KoolbaseDatabaseClient.batch], in order.
/// What a keyed [KoolbaseDatabase.mutate] returned (E4a).
///
/// On a first run, [results] holds each operation's result. On a retry the
/// server had already run, [replayed] is true, [outcome] holds what the
/// original write did (each record as that write left it) and [current] each
/// record as it is now, never merged. A record the caller can no longer read
/// comes back as `{\$id, readable: false}`, without values.
class KoolbaseMutationResult {
  final bool replayed;
  final List<KoolbaseBatchResult>? results;
  final List<KoolbaseMutationOutcome>? outcome;
  final List<Map<String, dynamic>?>? current;
  final bool valuesOmitted;

  const KoolbaseMutationResult({
    required this.replayed,
    this.results,
    this.outcome,
    this.current,
    this.valuesOmitted = false,
  });

  factory KoolbaseMutationResult.fromJson(Map<String, dynamic> json) {
    if (json['replayed'] == true) {
      return KoolbaseMutationResult(
        replayed: true,
        outcome: (json['outcome'] as List<dynamic>? ?? [])
            .map((o) =>
                KoolbaseMutationOutcome.fromJson(o as Map<String, dynamic>))
            .toList(),
        current: (json['current'] as List<dynamic>? ?? [])
            .map((c) => c == null ? null : Map<String, dynamic>.from(c as Map))
            .toList(),
        valuesOmitted: json['values_omitted'] == true,
      );
    }
    return KoolbaseMutationResult(
      replayed: false,
      results: (json['results'] as List<dynamic>? ?? [])
          .map((r) => KoolbaseBatchResult.fromJson(r as Map<String, dynamic>))
          .toList(),
    );
  }
}

/// What one operation of a keyed write did, as a replay reports it (E4a).
class KoolbaseMutationOutcome {
  final String type;
  final String? collection;
  final String? id;
  final int? revisionBefore;
  final int? revisionAfter;
  final bool? created;

  /// The record as the original write left it; null above the size cap.
  final Map<String, dynamic>? record;

  const KoolbaseMutationOutcome({
    required this.type,
    this.collection,
    this.id,
    this.revisionBefore,
    this.revisionAfter,
    this.created,
    this.record,
  });

  factory KoolbaseMutationOutcome.fromJson(Map<String, dynamic> json) {
    return KoolbaseMutationOutcome(
      type: json['type'] as String? ?? '',
      collection: json['collection'] as String?,
      id: json['id'] as String?,
      revisionBefore: (json['revision_before'] as num?)?.toInt(),
      revisionAfter: (json['revision_after'] as num?)?.toInt(),
      created: json['created'] as bool?,
      record: json['record'] == null
          ? null
          : Map<String, dynamic>.from(json['record'] as Map),
    );
  }
}

class KoolbaseBatchResult {
  /// The operation type: insert, update, delete, or upsert.
  final String type;

  /// The resulting record for insert/update/upsert; null for delete.
  final KoolbaseRecord? record;

  /// For upsert: true if a new record was inserted, false if one was updated.
  /// Null for non-upsert ops.
  final bool? created;

  /// True for a successful delete.
  final bool deleted;

  const KoolbaseBatchResult({
    required this.type,
    this.record,
    this.created,
    this.deleted = false,
  });

  factory KoolbaseBatchResult.fromJson(Map<String, dynamic> json) {
    return KoolbaseBatchResult(
      type: json['type'] as String? ?? '',
      record: json['record'] != null
          ? KoolbaseRecord.fromJson(json['record'] as Map<String, dynamic>)
          : null,
      created: json['created'] as bool?,
      deleted: json['deleted'] as bool? ?? false,
    );
  }
}

/// A stored vector retrieved by [KoolbaseDocRef.getVector]. The [vector]
/// field carries the float values exactly as stored on the server, and
/// the field-name + record-id pair identifies which slot they came from.
class KoolbaseVector {
  final String recordId;
  final String fieldName;
  final List<double> vector;
  final DateTime createdAt;
  final DateTime updatedAt;

  const KoolbaseVector({
    required this.recordId,
    required this.fieldName,
    required this.vector,
    required this.createdAt,
    required this.updatedAt,
  });

  factory KoolbaseVector.fromJson(Map<String, dynamic> json) {
    return KoolbaseVector(
      recordId: json['record_id'] as String,
      fieldName: json['field_name'] as String,
      vector: (json['vector'] as List)
          .map((e) => (e as num).toDouble())
          .toList(growable: false),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

/// A search over the fields it names, on the server (#160): records whose
/// text fields contain [text], ignoring case, inside the read rule and the
/// filters and before the page -- so the total and every page are of the
/// matches. A Choice field is searched by its labels ([choices]); a stored
/// value the field does not declare matches as itself. Empty [text] is no
/// search.
@immutable
class KoolbaseFieldSearch {
  final String text;

  /// Declared Text or Long text fields (any field, on a collection that
  /// declares none).
  final List<String> fields;

  /// Declared Choice fields, by their labels.
  final List<KoolbaseChoiceSearch> choices;

  const KoolbaseFieldSearch({
    required this.text,
    this.fields = const [],
    this.choices = const [],
  });

  /// Whether there is text to search.
  bool get isActive => text.trim().isNotEmpty;

  Map<String, dynamic> toJson() => {
        'text': text.trim(),
        'fields': fields,
        'choices': [for (final c in choices) c.toJson()],
      };

  @override
  bool operator ==(Object other) =>
      other is KoolbaseFieldSearch &&
      jsonEncode(other.toJson()) == jsonEncode(toJson());

  @override
  int get hashCode => jsonEncode(toJson()).hashCode;
}

/// One Choice field in a [KoolbaseFieldSearch]: the stored [values] whose
/// label contains the search text, and every value the field declares
/// ([listed]). The server checks both against the declaration.
@immutable
class KoolbaseChoiceSearch {
  final String field;
  final List<String> values;
  final List<String> listed;

  const KoolbaseChoiceSearch({
    required this.field,
    required this.values,
    required this.listed,
  });

  Map<String, dynamic> toJson() =>
      {'field': field, 'values': values, 'listed': listed};
}

/// Retrieval strategy for [KoolbaseCollectionQuery.searchSemantic].
///
/// - [semantic] — pure vector search via HNSW on cosine distance. Best for
///   fuzzy / conceptual queries where exact term match isn't required.
/// - [lexical] — pure BM25 over the field's source text (Postgres
///   `ts_rank_cd`). Best for exact terms, codes, names, acronyms.
/// - [hybrid] — vector + lexical fused with reciprocal rank fusion
///   (k=60). Generally the strongest default for production search.
enum KoolbaseSearchMode {
  semantic,
  lexical,
  hybrid;

  /// Wire format expected by the Koolbase API.
  String get wireValue {
    switch (this) {
      case KoolbaseSearchMode.semantic:
        return 'semantic';
      case KoolbaseSearchMode.lexical:
        return 'lexical';
      case KoolbaseSearchMode.hybrid:
        return 'hybrid';
    }
  }
}

/// One ranked hit from a semantic search. [record] carries the full
/// record (same wire shape as a record returned by query/get), and
/// [distance] is the cosine distance between the query vector and the
/// stored vector — lower means more similar. Range: 0 (identical
/// direction) to 2 (opposite direction).
class KoolbaseSemanticHit {
  final KoolbaseRecord record;
  final double distance;

  const KoolbaseSemanticHit({
    required this.record,
    required this.distance,
  });

  factory KoolbaseSemanticHit.fromJson(Map<String, dynamic> json) {
    return KoolbaseSemanticHit(
      record: KoolbaseRecord.fromJson(json['record'] as Map<String, dynamic>),
      distance: (json['distance'] as num).toDouble(),
    );
  }
}

/// Result of [KoolbaseQuery.searchSemantic]. [hits] is the ranked list
/// of nearest neighbors (best match first); [total] is the count of
/// hits returned (matches `hits.length` in v1 — preserved as a separate
/// field for future pagination).
class KoolbaseSemanticSearchResult {
  final List<KoolbaseSemanticHit> hits;
  final int total;

  const KoolbaseSemanticSearchResult({
    required this.hits,
    required this.total,
  });
}
