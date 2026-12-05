import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import 'seen_records.dart';
import 'package:koolbase_flutter/koolbase_flutter.dart';
import 'offline/cache_store.dart';
import 'offline/write_queue.dart';
import '../network/session_client.dart';

/// Broadcast stream controllers for background refresh notifications.
/// Keyed by QUERY identity (collection + filters + user — see streamKey),
/// so distinct queries on one collection never share a stream. Controllers
/// live for the process lifetime; the map is bounded by the number of
/// distinct query shapes an app uses.
final Map<String, StreamController<QueryResult>> _refreshControllers = {};

/// Re-fetch closures for open streams, keyed the same way as the controllers.
///
/// A write needs to refresh every open query on that collection, and the only
/// thing that knows how to re-run a query is the query itself. A key carries
/// the collection, filters, and user — but not the ordering, limit, or
/// populated fields — so a refresh rebuilt from a key alone would be a
/// DIFFERENT query, pushing the wrong records into someone's stream.
final Map<String, Future<void> Function()> _refreshers = {};

/// Refreshes every open query on a collection, after a write.
///
/// Each query re-runs itself and pushes its own result, so a stream only ever
/// receives records matching its own filters.
Future<void> refreshCollectionStreams(String collection) async {
  final prefix = '$collection:';
  final refreshers = _refreshers.entries
      .where((e) => e.key.startsWith(prefix))
      .map((e) => e.value)
      .toList();

  for (final refresh in refreshers) {
    try {
      await refresh();
    } catch (e) {
      debugPrint('[Koolbase] Stream refresh failed after write: $e');
    }
  }
}

/// Refreshes every open query, on every collection.
///
/// For a write whose collection is not known -- a delete of a record never
/// read on this device -- rather than guessing which streams it affects.
Future<void> refreshAllCollectionStreams() async {
  for (final refresh in _refreshers.values.toList()) {
    try {
      await refresh();
    } catch (e) {
      debugPrint('[Koolbase] Stream refresh failed after write: $e');
    }
  }
}

/// After a write through a document reference: its collection's streams in
/// the background, as the client's writes do -- every stream when the
/// collection is not known.
void _refreshStreamsAfterWrite(String? collection) {
  unawaited(collection == null
      ? refreshAllCollectionStreams()
      : refreshCollectionStreams(collection));
}

var _nextRecordRefresher = 0;

/// Registers what a shown record re-reads after the app's own write to
/// [collection] (R125), as a list's stream is registered; returns the
/// unregister. For the SDK's own record view; not for apps.
void Function() koolbaseRegisterRecordRefresher(
  String collection,
  Future<void> Function() refresh,
) {
  final key = '$collection:record:${++_nextRecordRefresher}';
  _refreshers[key] = refresh;
  return () => _refreshers.remove(key);
}

/// Registers a refresher directly.
///
/// Tests only — in production this happens when a query's stream is first
/// listened to. Exposed because the registry is private to this library and
/// the property worth testing is which refreshers a write runs.
@visibleForTesting
void debugRegisterStreamRefresher(String key, Future<void> Function() refresh) {
  _refreshers[key] = refresh;
}

/// Clears the registry between tests. It lives for the process, so without
/// this one test's registrations leak into the next.
@visibleForTesting
void debugClearStreamRefreshers() {
  _refreshers.clear();
}

StreamController<QueryResult> _getController(String collection) {
  if (!_refreshControllers.containsKey(collection) ||
      _refreshControllers[collection]!.isClosed) {
    _refreshControllers[collection] = StreamController<QueryResult>.broadcast();
  }
  return _refreshControllers[collection]!;
}

/// Fluent query builder for a collection
class KoolbaseQuery {
  final String baseUrl;
  final String publicKey;
  final String collectionName;
  final String? _userId;
  final Future<String?> Function()? _accessTokenProvider;
  final Future<void> Function()? _onSessionExpired;
  final CacheStore? _cacheStore;
  final Map<String, dynamic> _filters = {};
  final List<String> _populate = [];
  int _limit = 20;
  int _offset = 0;
  String? _orderBy;
  bool _orderDesc = false;

  /// The HTTP client every request goes through. Injected so a test can
  /// substitute one; the database client passes its own, so a client set
  /// at initialize reaches every query. Before this, every query called
  /// the package-level http.post and the injected client was cosmetic.
  final http.Client _client;

  KoolbaseQuery({
    required this.baseUrl,
    required this.publicKey,
    required this.collectionName,
    String? userId,
    Future<String?> Function()? accessTokenProvider,
    Future<void> Function()? onSessionExpired,
    CacheStore? cacheStore,
    WriteQueue? writeQueue,
    http.Client? client,
  })  : _userId = userId,
        _accessTokenProvider = accessTokenProvider,
        _onSessionExpired = onSessionExpired,
        _cacheStore = cacheStore,
        _client = client ?? koolbaseHttp;

  Future<Map<String, String>> _headers() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-api-key': publicKey,
    };
    final token = await _accessTokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  KoolbaseQuery where(String field, {required dynamic isEqualTo}) {
    _filters[field] = isEqualTo;
    return this;
  }

  KbWhere? _tree;
  List<KbSort> _sortBy = const [];
  String? _zone;

  /// A typed filter (#165): see [KbWhere]. Not combined with
  /// [where] or [orderBy] on one query; use one or the other.
  KoolbaseQuery filter(KbWhere tree) {
    _tree = tree;
    return this;
  }

  /// A typed sort (#165): up to 3 fields; the record's id breaks ties.
  KoolbaseQuery sort(List<KbSort> fields) {
    _sortBy = List.unmodifiable(fields);
    return this;
  }

  /// The IANA zone relative times and `on` resolve in. By default the
  /// device's own.
  KoolbaseQuery timezone(String iana) {
    _zone = iana;
    return this;
  }

  bool get _typed => _tree != null || _sortBy.isNotEmpty || _zone != null;

  /// The typed query's part of this query's identity: two queries on one
  /// collection with different trees never share a cache entry or a
  /// stream.
  String get _typedKey => !_typed
      ? ''
      : '|q:${jsonEncode({
              'where': _tree?.toJson(),
              'sort': [for (final s in _sortBy) s.toJson()],
              'timezone': _zone
            })}';

  KoolbaseQuery limit(int value) {
    _limit = value;
    return this;
  }

  KoolbaseQuery offset(int value) {
    _offset = value;
    return this;
  }

  KoolbaseFieldSearch? _fieldSearch;

  /// Searches the fields [search] names, on the server (#160). A searched
  /// query always asks the server and is not kept in the offline cache: its
  /// answer is the server's. Empty text: no search.
  KoolbaseQuery fieldSearch(KoolbaseFieldSearch? search) {
    _fieldSearch = (search != null && search.isActive) ? search : null;
    return this;
  }

  /// The search this query runs, if any.
  @protected
  KoolbaseFieldSearch? get currentFieldSearch => _fieldSearch;

  KoolbaseQuery orderBy(String field, {bool descending = false}) {
    _orderBy = field;
    _orderDesc = descending;
    return this;
  }

  /// Populate related records from another collection.
  ///
  /// Pass one or more strings in the format "field_name:collection_name".
  ///
  /// Example:
  /// ```dart
  /// await Koolbase.db
  ///   .collection('posts')
  ///   .populate(['author_id:users'])
  ///   .get();
  /// ```
  KoolbaseQuery populate(List<String> fields) {
    _populate.addAll(fields);
    return this;
  }

  /// Stream of fresh results after background network refresh.
  /// Listen to this to update UI when fresh data arrives.
  ///
  /// Example:
  /// ```dart
  /// Koolbase.db.collection('posts').stream.listen((result) {
  ///   setState(() => posts = result.records);
  /// });
  /// ```

  /// Results for this query as they change.
  ///
  /// Fetches on first listen rather than waiting for someone else to call
  /// [get]. A stream that stays silent until an unrelated call happens to
  /// populate the cache is indistinguishable from a broken one.
  Stream<QueryResult> get stream {
    final controller = _getController(streamKey);

    // Registered so a write to this collection can refresh THIS query,
    // with its ordering and limit intact.
    _refreshers[streamKey] = () => _refreshFromNetwork(streamKey);

    // Seed on first listen. Scheduled rather than awaited so the caller gets
    // a stream back synchronously.
    scheduleMicrotask(() async {
      try {
        final seed = await get();
        if (!controller.isClosed) controller.add(seed);
      } catch (e) {
        if (!controller.isClosed) controller.addError(e);
      }
    });

    return controller.stream;
  }

  /// The per-query stream identity: same construction as [get]'s cache key,
  /// so a stream only ever carries refreshes for THIS query. Keying by
  /// collection name alone let two different queries on one collection
  /// contaminate each other's listeners with the wrong records.
  ///
  /// Public API: consumers that manage subscriptions across rebuilt query
  /// instances (e.g. KoolbaseCollectionController) compare identities with
  /// this rather than object identity.
  ///
  /// A searched query's identity includes its search (#160): its stream
  /// never carries the matches to the unsearched list's listeners.
  String get streamKey {
    final key =
        CacheStore.buildKey(collectionName, _filters, _userId) + _typedKey;
    final s = _fieldSearch;
    return s == null ? key : '$key|search:${jsonEncode(s.toJson())}';
  }

  /// Fetch records — cache-first with background network refresh.
  ///
  /// Returns cached data immediately if available, then refreshes
  /// from the network in the background and emits via [stream].
  /// Runs the query.
  ///
  /// By default this is cache-first (SWR): a cached result returns
  /// immediately with [QueryResult.isFromCache] true, and a background
  /// network refresh lands in [stream]. Pass [fresh] to skip the cache and
  /// return the network's answer directly — required for read-after-write
  /// (verifying the effect of a write you just made), reconciliation, and
  /// any local projection that must only ingest server-provenance data.
  /// A fresh read still updates the cache, so SWR callers benefit from it.
  Future<QueryResult> get({bool fresh = false}) async {
    final cacheKey = CacheStore.buildKey(
          collectionName,
          _filters,
          _userId,
        ) +
        _typedKey;

    // A search's answer is the server's (#160), never a cached one.
    if (fresh || _fieldSearch != null) {
      return await _fetchFromNetwork(cacheKey);
    }

    // 1. Try cache first
    if (_cacheStore != null) {
      final cached = await _cacheStore!.getQuery(cacheKey);
      if (cached != null) {
        final records = cached.map((e) => KoolbaseRecord.fromJson(e)).toList();
        // Fire background refresh without blocking
        _refreshFromNetwork(cacheKey);
        return QueryResult(
          records: records,
          total: records.length,
          isFromCache: true,
        );
      }
    }

    // 2. No cache — fetch from network
    return await _fetchFromNetwork(cacheKey);
  }

  /// Re-fetches and pushes the result to this query's stream.
  ///
  /// Returns the future so a caller that needs the refresh to have LANDED —
  /// the post-write refresh does — can await it. Fire-and-forget callers
  /// simply ignore it, as before.
  Future<void> _refreshFromNetwork(String cacheKey) {
    return _fetchFromNetwork(cacheKey).then((result) {
      _getController(cacheKey).add(result);
    }).catchError((Object e) async {
      debugPrint('[Koolbase] Background refresh failed: $e');
      // The server cannot be reached: what the device has saved -- which an
      // offline add, edit or delete has just updated -- so an open list shows
      // the user's own change, marked as saved data.
      final saved = await _cacheStore?.getQuery(cacheKey);
      if (saved == null) return;
      final records = saved.map(KoolbaseRecord.fromJson).toList();
      _getController(cacheKey).add(QueryResult(
        records: records,
        total: records.length,
        isFromCache: true,
      ));
    });
  }

  Future<QueryResult> _fetchFromNetwork(String cacheKey) async {
    // One language per request (#165): the server refuses both.
    final typed = _typed;
    if (typed && (_filters.isNotEmpty || _orderBy != null)) {
      throw ArgumentError(
          'filter, sort and timezone are not combined with where(isEqualTo:) or orderBy: use one or the other');
    }
    final zone = typed ? (_zone ?? await koolbaseDeviceZone()) : null;
    final body = <String, dynamic>{
      'collection': collectionName,
      if (!typed) 'filters': _filters,
      'limit': _limit,
      'offset': _offset,
      if (!typed && _orderBy != null) 'order_by': _orderBy,
      if (!typed) 'order_desc': _orderDesc,
      if (_tree != null) 'where': _tree!.toJson(),
      if (_sortBy.isNotEmpty) 'sort': [for (final s in _sortBy) s.toJson()],
      if (zone != null) 'timezone': zone,
      if (_populate.isNotEmpty) 'populate': _populate,
      if (_fieldSearch != null) 'field_search': _fieldSearch!.toJson(),
    };

    final res = await _client
        .post(
          Uri.parse('$baseUrl/v1/sdk/db/query'),
          headers: await _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired, fallbackMessage: 'Query failed');
    }

    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final records = (data['records'] as List)
        .map((e) => KoolbaseRecord.fromJson(e as Map<String, dynamic>))
        .toList();

    // Kept in memory too (#103): a detail screen opened from this list shows
    // the record at once, even where there is no offline storage (web).
    for (final r in records) {
      SeenRecords.remember(_userId, r);
    }

    // Save to cache
    if (_cacheStore != null) {
      final asJson = records.map((r) => r.toJson()).toList();
      // Not a search's answer as the query's (#160): the query cache is
      // keyed without it, and would hand the matches back as the whole
      // list. Its records are kept one by one below, as any are.
      if (_fieldSearch == null) {
        await _cacheStore!.saveQuery(cacheKey, collectionName, asJson);
      }
      // Also individually, so a record the user has seen can be edited
      // offline. The query cache says what a query returned; the record cache
      // says what the SDK last saw of each record, and a mutation baseline
      // belongs to the second.
      await _cacheStore!.cacheRecordsFromQuery(collectionName, asJson, _userId);
    }

    return QueryResult(
      records: records,
      total: data['total'] as int,
      isFromCache: false,
    );
  }

  /// final result = await Koolbase.db.collection('articles').searchSemantic(
  ///   field: 'content_embedding',
  ///   queryText: 'how do I configure CI/CD?',
  ///   limit: 10,
  /// );
  ///
  /// // Client-side embedding (when you've already encoded the query):
  /// final result = await Koolbase.db.collection('articles').searchSemantic(
  ///   field: 'content_embedding',
  ///   queryVector: precomputed,
  ///   limit: 10,
  /// );
  ///
  /// // Hybrid search (vector + BM25, RRF-fused):
  /// final result = await Koolbase.db.collection('articles').searchSemantic(
  ///   field: 'content_embedding',
  ///   queryText: 'how do I configure CI/CD?',
  ///   mode: KoolbaseSearchMode.hybrid,
  ///   minSimilarity: 70,
  /// );
  /// ```
  ///
  /// [mode] selects the retrieval strategy:
  /// - [KoolbaseSearchMode.semantic] (default) — pure vector search via HNSW
  /// - [KoolbaseSearchMode.lexical] — pure BM25 over the field's source text
  /// - [KoolbaseSearchMode.hybrid] — vector + lexical fused with reciprocal
  ///   rank fusion (k=60). Generally the strongest default for production.
  ///
  /// [minSimilarity], if set (0..100), filters out results below the given
  /// similarity percentage. Server-side filter — saves bandwidth on weak
  /// matches. Only valid for semantic and hybrid; setting it on lexical
  /// throws a server-side validation error (BM25 ranks aren't comparable
  /// to cosine similarity).
  ///
  /// Throws [KoolbaseNotFoundException] if [field] is not declared on
  /// this collection. Throws [KoolbaseVectorDimensionMismatchException]
  /// if [queryVector]'s length does not match the field's dimension.
  /// Throws [ArgumentError] if both or neither of [queryVector] / [queryText]
  /// are supplied, or if [minSimilarity] is outside 0..100.
  Future<KoolbaseSemanticSearchResult> searchSemantic({
    required String field,
    List<double>? queryVector,
    String? queryText,
    int limit = 20,
    Map<String, dynamic>? where,
    KoolbaseSearchMode mode = KoolbaseSearchMode.semantic,
    double? minSimilarity,
    KbWhere? filter,
    String? timezone,
  }) async {
    // searchSemantic filter (#173): the typed tree list queries take
    // ([filter]), applied inside the collection's read rule in every mode.
    // Not with [where], the older map of equals.
    if (filter != null && where != null && where.isNotEmpty) {
      throw ArgumentError('Provide filter or where, not both.');
    }
    final hasVector = queryVector != null && queryVector.isNotEmpty;
    final hasText = queryText != null && queryText.trim().isNotEmpty;
    if (!hasVector && !hasText) {
      throw ArgumentError('Provide either queryVector or queryText.');
    }
    if (hasVector && hasText) {
      throw ArgumentError('Provide only one of queryVector or queryText.');
    }
    if (minSimilarity != null && (minSimilarity < 0 || minSimilarity > 100)) {
      throw ArgumentError(
          'minSimilarity must be between 0 and 100, got $minSimilarity.');
    }
    final body = <String, dynamic>{
      'collection': collectionName,
      'field': field,
      'limit': limit,
      if (hasVector) 'query_vector': queryVector,
      if (hasText) 'query_text': queryText,
      if (where != null && where.isNotEmpty) 'where': where,
      if (filter != null) 'filter': filter.toJson(),
      if (filter != null) 'timezone': timezone ?? await koolbaseDeviceZone(),
      // Always send mode so the server uses the SDK's intent rather than
      // its own default. Omitting for `semantic` would also work (server
      // defaults to semantic) but explicit is safer if defaults ever shift.
      'mode': mode.wireValue,
      if (minSimilarity != null) 'min_similarity': minSimilarity,
    };
    final res = await _client
        .post(
          Uri.parse('$baseUrl/v1/sdk/db/search-semantic'),
          headers: await _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Semantic search failed');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final hits = (data['results'] as List<dynamic>? ?? [])
        .map((e) => KoolbaseSemanticHit.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    return KoolbaseSemanticSearchResult(hits: hits, total: hits.length);
  }

  /// Queue an embedding job for a record on this collection. The server's
  /// embedding worker picks it up within ~1 second, calls the configured
  /// provider, and writes the resulting vector to the record.
  ///
  /// If [text] is omitted, the value of the vector field's configured
  /// `source_field` on the record is used. Pass [text] explicitly for
  /// backfills, A/B comparisons, or when you want to embed something other
  /// than the record's source field.
  ///
  /// ```dart
  /// // Re-embed using the record's content field (the configured source):
  /// await Koolbase.db.collection('articles').embedText(
  ///   recordId: article.id,
  ///   vectorField: 'content_embedding',
  /// );
  ///
  /// // Embed a custom string for this record:
  /// await Koolbase.db.collection('articles').embedText(
  ///   recordId: article.id,
  ///   vectorField: 'content_embedding',
  ///   text: '${article.title}\n\n${article.summary}',
  /// );
  /// ```
  ///
  /// Returns when the job is queued — not when the vector lands. Poll the
  /// vector via [KoolbaseDocRef.getVector] if you need to wait for it.
  Future<void> embedText({
    required String recordId,
    required String vectorField,
    String? text,
  }) async {
    final body = <String, dynamic>{
      'collection': collectionName,
      'record_id': recordId,
      'vector_field': vectorField,
      if (text != null && text.isNotEmpty) 'text': text,
    };

    final res = await _client
        .post(
          Uri.parse('$baseUrl/v1/sdk/db/embed-text'),
          headers: await _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'embedText failed');
    }
  }
}

/// Document reference for single record operations
class KoolbaseDocRef {
  final String baseUrl;
  final String publicKey;
  final String recordId;
  final Future<String?> Function()? _accessTokenProvider;
  final Future<void> Function()? _onSessionExpired;
  final CacheStore? _cacheStore;
  final String? _userId;

  /// Queues a mutation that could not reach the server because the network
  /// was unreachable. Null when offline support is not configured, in which
  /// case update and delete surface the failure as they always did.
  final WriteQueue? _writeQueue;

  KoolbaseDocRef({
    required this.baseUrl,
    required this.publicKey,
    required this.recordId,
    Future<String?> Function()? accessTokenProvider,
    Future<void> Function()? onSessionExpired,
    CacheStore? cacheStore,
    String? userId,
    WriteQueue? writeQueue,
    http.Client? client,
  })  : _accessTokenProvider = accessTokenProvider,
        _onSessionExpired = onSessionExpired,
        _cacheStore = cacheStore,
        _userId = userId,
        _writeQueue = writeQueue,
        _client = client ?? koolbaseHttp;

  /// See KoolbaseQuery._client.
  final http.Client _client;

  Future<Map<String, String>> _headers() async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-api-key': publicKey,
    };
    final token = await _accessTokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    return headers;
  }

  /// The device's saved copy of this record: what this device last read, with
  /// the changes queued on it applied. Never contacts the server. Null when
  /// there is none: never read here, or deleted on this device.
  ///
  /// For showing something at once while [get] asks the server -- saved-first,
  /// never saved-only. The saved copy holds data and revision, not the
  /// timestamps: createdAt and updatedAt are the epoch here.
  Future<KoolbaseRecord?> getSaved() async {
    final resolved = await _resolveBaseline();
    // No offline copy (none kept, or the web build): what this app read
    // in memory, if it read it (#103).
    if (resolved == null) return SeenRecords.recall(_userId, recordId);
    final epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
    return KoolbaseRecord(
      id: recordId,
      collection: resolved.collection,
      data: Map<String, dynamic>.of(resolved.baseline),
      createdAt: epoch,
      updatedAt: epoch,
      revision: resolved.revision,
    );
  }

  Future<KoolbaseRecord> get() async {
    final res = await _client
        .get(
          Uri.parse('$baseUrl/v1/sdk/db/records/$recordId'),
          headers: await _headers(),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Record not found');
    }
    final record =
        KoolbaseRecord.fromJson(jsonDecode(res.body) as Map<String, dynamic>);
    SeenRecords.remember(_userId, record);

    // Cached individually, with its revision, so a record the user has opened
    // can be edited offline. Reading one record then editing it is the ordinary
    // flow — without this the most common path would have no baseline and the
    // edit would be refused.
    final col = record.collection;
    if (col != null) {
      await _cacheStore?.saveRecord(record.id, col, record.data, _userId,
          revision: record.revision);
    }
    return record;
  }

  /// Applies a partial update, merging with what is already stored.
  ///
  /// Offline, the change is queued and replayed when connectivity returns — but
  /// only if the SDK knows what the record looked like when the change was
  /// composed. That baseline is what lets replay tell an untouched record from
  /// one someone else changed meanwhile; without it the write would be applied
  /// blindly, overwriting whatever happened while the device was away.
  ///
  /// Throws [KoolbaseOfflineBaselineUnavailableException] when there is no such
  /// baseline: read the record first, or make the change online.
  /// Applies a partial update, merging with what is already stored.
  ///
  /// Pass [expectedRevision] to make the write conditional: it applies only if
  /// the record still carries that revision, and throws
  /// [KoolbaseRevisionMismatchException] — carrying the record as it now stands
  /// — otherwise. Without it the write applies regardless, which is fine when
  /// one thing writes a record at a time and a silent lost update when two do.
  ///
  /// The check and the write are one operation on the server, so nothing can
  /// land between them. Reading a record, comparing it yourself, then writing
  /// cannot promise that.
  Future<KoolbaseRecord> update(
    Map<String, dynamic> data, {
    int? expectedRevision,

    /// Runs this update exactly once (E4a).
    String? idempotencyKey,
  }) async {
    Map<String, dynamic>? baseline;
    int? baseRevision;
    String? collection;

    // Resolved before the request, so a network failure has somewhere to go.
    if (_writeQueue != null) {
      final resolved = await _resolveBaseline();
      baseline = resolved?.baseline;
      baseRevision = resolved?.revision;
      collection = resolved?.collection;
    }

    if (_writeQueue != null && await _certainlyOffline()) {
      return _queueUpdate(data, baseline, baseRevision, collection);
    }

    final http.Response res;
    try {
      res = await _client
          .patch(
            Uri.parse('$baseUrl/v1/sdk/db/records/$recordId'),
            headers: {
              ...await _headers(),
              if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
            },
            // Deliberately unconditional. This release adds optimistic
            // concurrency to queued replay only: a direct online write keeps the
            // overwrite semantics applications already depend on, and making
            // every write conditional because a revision happens to be cached
            // would be a breaking change nobody opted into. An explicit
            // conditional API comes later.
            body: jsonEncode({
              'data': data,
              if (expectedRevision != null)
                'expected_revision': expectedRevision,
            }),
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      // The network was unreachable. A server that answered — with a rejection,
      // a conflict, anything — is not this case and must never be queued.
      if (_writeQueue == null) rethrow;
      return _queueUpdate(data, baseline, baseRevision, collection);
    }

    if (res.statusCode != 200) {
      final error = await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Update failed');
      // Refused as stale: the server holds newer data, so show it.
      if (error is KoolbaseRevisionMismatchException) {
        _refreshStreamsAfterWrite(collection);
      }
      throw error;
    }

    final record =
        KoolbaseRecord.fromJson(jsonDecode(res.body) as Map<String, dynamic>);

    final col = record.collection ?? collection;
    if (col != null) {
      await _cacheStore?.saveRecord(record.id, col, record.data, _userId,
          revision: record.revision);
    }
    // Live lists showing this collection re-run, as after the client's writes
    // (they did not: an update through doc() left every list stale).
    _refreshStreamsAfterWrite(col);
    return record;
  }

  /// Defers an update until the network returns.
  ///
  /// Reached two ways — the device reporting no network, or a request that
  /// failed to reach the server — and both need identical handling, so they
  /// share one path rather than two that drift.
  Future<KoolbaseRecord> _queueUpdate(
    Map<String, dynamic> data,
    Map<String, dynamic>? baseline,
    int? baseRevision,
    String? collection,
  ) async {
    // Checked before the collection: a record never seen has neither, and the
    // useful thing to say is "read it first", not the socket error underneath.
    if (baseline == null || collection == null) {
      throw const KoolbaseOfflineBaselineUnavailableException(
          'This record must be read at least once before it can be updated offline.');
    }
    // Signed out and offline: refuse rather than file an orphaned write —
    // a null-owner queue row is invisible to every per-user read and replay.
    if (_userId == null) {
      throw const KoolbaseUnauthenticatedException(
        'Signed out and offline — this change cannot be queued for sync.',
      );
    }
    await _writeQueue!.enqueue(
      collection: collection,
      operation: 'update',
      payload: data,
      recordId: recordId,
      userId: _userId,
      baseline: baseline,
      baseRevision: baseRevision,
    );
    final merged = {...baseline, ...data};
    await _cacheStore?.saveRecord(recordId, collection, merged, _userId,
        revision: baseRevision);
    // And in the saved lists, so they show what the user just changed.
    await _cacheStore?.updateInQueries(collection, recordId, data);
    _refreshStreamsAfterWrite(collection);
    // Optimistic: durable locally and queued to send, not yet accepted.
    return KoolbaseRecord(
      id: recordId,
      collection: collection,
      data: merged,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      revision: baseRevision,
    );
  }

  /// Defers a delete until the network returns.
  Future<void> _queueDelete(
    Map<String, dynamic>? baseline,
    int? baseRevision,
    String? collection,
  ) async {
    if (baseline == null || collection == null) {
      throw const KoolbaseOfflineBaselineUnavailableException(
          'This record must be read at least once before it can be deleted offline.');
    }
    // Signed out and offline: refuse rather than file an orphaned write —
    // a null-owner queue row is invisible to every per-user read and replay.
    if (_userId == null) {
      throw const KoolbaseUnauthenticatedException(
        'Signed out and offline — this change cannot be queued for sync.',
      );
    }
    await _writeQueue!.enqueue(
      collection: collection,
      operation: 'delete',
      payload: const {},
      recordId: recordId,
      userId: _userId,
      baseline: baseline,
      baseRevision: baseRevision,
    );
    // The queued write holds its own copy of the baseline, so removing the
    // cached record now costs nothing and keeps local reads consistent with what
    // the user just did.
    await _cacheStore?.deleteRecord(recordId);
    // Saved lists included.
    await _cacheStore?.removeFromQueries(collection, recordId);
    _refreshStreamsAfterWrite(collection);
  }

  /// Whether the device reports having no network at all.
  ///
  /// Used only to take the offline path sooner. A request to an unreachable
  /// server waits out its timeout before failing, so an offline edit appears to
  /// hang for ten seconds before succeeding — the interface feels broken at
  /// exactly the moment the feature is doing its job.
  ///
  /// Never used to decide that a request *would* succeed. Connectivity says an
  /// interface is up, not that the server can be reached: a device behind a
  /// captive portal reports connected and every request fails. So a positive
  /// answer changes nothing and the request proceeds as before.
  Future<bool> _certainlyOffline() async {
    try {
      final results = await Connectivity().checkConnectivity();
      return results.every((r) => r == ConnectivityResult.none);
    } catch (_) {
      // If connectivity cannot be determined, assume it is fine and let the
      // request decide. Guessing offline would queue writes that could have
      // been sent.
      return false;
    }
  }

  /// The record's state as the SDK last knew it, for composing an offline
  /// mutation against.
  ///
  /// Two sources, in order. A record created offline is not in the cache as a
  /// server record, but its queued insert holds the state a later edit builds
  /// on — insert-then-correct is the ordinary offline sequence. Otherwise the
  /// cached copy, with the revision it was read at.
  ///
  /// Null when neither exists: never seen on this device, or a queued delete has
  /// already removed it locally.
  Future<({Map<String, dynamic> baseline, int? revision, String collection})?>
      _resolveBaseline() async {
    final pending = await _writeQueue?.pendingForRecord(recordId) ?? const [];
    if (pending.isNotEmpty) {
      final projected = await _writeQueue?.projectedState(recordId);
      if (projected == null) return null; // the chain ends in a delete
      return (
        baseline: projected,
        revision: pending.last.baseRevision,
        collection: pending.first.collection,
      );
    }
    final cached = await _cacheStore?.getRecordWithCollection(recordId);
    if (cached == null) return null;
    return (
      baseline: cached.data,
      revision: await _cacheStore?.revisionFor(recordId),
      collection: cached.collection,
    );
  }

  /// Deletes the record.
  ///
  /// Offline, the delete is queued and replayed when connectivity returns, but
  /// only when the SDK knows what the record looked like at the time. A delete
  /// replayed blindly would remove something the user last saw hours earlier and
  /// which may have changed since — the most destructive kind of stale write.
  ///
  /// Throws [KoolbaseOfflineBaselineUnavailableException] when there is no such
  /// baseline: read the record first, or delete it while online.
  /// Deletes the record.
  ///
  /// Pass [expectedRevision] to make it conditional: the delete applies only if
  /// the record still carries that revision. Worth doing where a record may have
  /// changed since it was read — removing something on the strength of a version
  /// the user saw an hour ago is the more destructive kind of stale write.
  Future<void> delete({
    int? expectedRevision,

    /// Runs this delete exactly once (E4a).
    String? idempotencyKey,
  }) async {
    Map<String, dynamic>? baseline;
    int? baseRevision;
    String? collection;

    if (_writeQueue != null) {
      final resolved = await _resolveBaseline();
      baseline = resolved?.baseline;
      baseRevision = resolved?.revision;
      collection = resolved?.collection;
    }

    if (_writeQueue != null && await _certainlyOffline()) {
      return _queueDelete(baseline, baseRevision, collection);
    }

    final http.Response res;
    try {
      res = await _client
          .delete(
            Uri.parse(
                '$baseUrl/v1/sdk/db/records/$recordId${expectedRevision != null ? '?expected_revision=$expectedRevision' : ''}'),
            headers: {
              ...await _headers(),
              if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
            },
          )
          .timeout(const Duration(seconds: 10));
    } catch (_) {
      if (_writeQueue == null) rethrow;
      return _queueDelete(baseline, baseRevision, collection);
    }

    if (res.statusCode != 204) {
      final error = await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Delete failed');
      // Refused as stale: the server holds newer data, so show it.
      if (error is KoolbaseRevisionMismatchException) {
        _refreshStreamsAfterWrite(collection);
      }
      throw error;
    }
    await _cacheStore?.deleteRecord(recordId);
    // Live lists showing this collection re-run -- every one when the
    // record's collection is not known (never read on this device).
    _refreshStreamsAfterWrite(collection);
  }

  /// Write (or replace) a vector for this record on the named [field].
  ///
  /// The field must already be declared on the collection (dashboard or
  /// CLI). [vector]'s length must match the field's declared dimension;
  /// otherwise throws [KoolbaseVectorDimensionMismatchException].
  ///
  /// Online-only (no offline cache for vectors).
  ///
  /// ```dart
  /// await Koolbase.db.doc(articleId).setVector(
  ///   'embedding',
  ///   await myEmbeddingModel.encode(article.content),
  /// );
  /// ```
  ///
  /// Throws [KoolbaseNotFoundException] if the record or vector field
  /// does not exist; throws [KoolbasePermissionException] if the caller
  /// is not allowed to write this record per the collection's write rule;
  /// throws [KoolbaseAutoEmbeddingManagedException] if Koolbase embeds the
  /// field itself -- write the record's fields instead.
  Future<void> setVector(String field, List<double> vector) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/v1/sdk/db/set-vector'),
          headers: await _headers(),
          body: jsonEncode({
            'record_id': recordId,
            'field': field,
            'vector': vector,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 204) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Set vector failed');
    }
  }

  /// Read this record's stored vector on the named [field].
  ///
  /// Returns the full [KoolbaseVector] including the float values plus
  /// timestamps. Throws [KoolbaseNotFoundException] if either the
  /// field is not declared, or no vector has been set for this record
  /// on this field. Throws [KoolbasePermissionException] if the caller
  /// cannot read this record per the collection's read rule.
  ///
  /// Online-only.
  ///
  /// ```dart
  /// final v = await Koolbase.db.doc(articleId).getVector('embedding');
  /// print('${v.vector.length}-dim vector, updated ${v.updatedAt}');
  /// ```
  Future<KoolbaseVector> getVector(String field) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/v1/sdk/db/get-vector'),
          headers: await _headers(),
          body: jsonEncode({
            'record_id': recordId,
            'field': field,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 200) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Get vector failed');
    }
    return KoolbaseVector.fromJson(
        jsonDecode(res.body) as Map<String, dynamic>);
  }

  /// Remove this record's stored vector on the named [field].
  ///
  /// Online-only. Throws [KoolbaseNotFoundException] if no vector is
  /// set for (record, field); throws [KoolbasePermissionException] if
  /// the caller cannot write this record per the collection's write rule.
  ///
  /// Note: this removes the vector from the dimension table but does NOT
  /// remove the field declaration itself — the field stays on the
  /// collection and is still settable on other records.
  Future<void> deleteVector(String field) async {
    final res = await _client
        .post(
          Uri.parse('$baseUrl/v1/sdk/db/delete-vector'),
          headers: await _headers(),
          body: jsonEncode({
            'record_id': recordId,
            'field': field,
          }),
        )
        .timeout(const Duration(seconds: 10));

    if (res.statusCode != 204) {
      throw await koolbaseDataErrorNotifying(res,
          onSessionExpired: _onSessionExpired,
          fallbackMessage: 'Delete vector failed');
    }
  }
}
