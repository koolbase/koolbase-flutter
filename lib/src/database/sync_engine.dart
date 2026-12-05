import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../koolbase_exception.dart';
import 'database_exceptions.dart';
import 'offline/cache_store.dart';
import 'offline/local_database.dart';
import 'offline/write_queue.dart';
import '../network/session_client.dart';

/// Raised when a queued write cannot be replayed no matter how many times it is
/// tried — an update or delete with no record id, or an operation the SDK does
/// not recognise.
///
/// Distinct from a transient failure so the queue can discard it immediately
/// rather than retrying it to death or holding it forever. The two sync
/// implementations this file replaced did one of those each.
/// Raised when the server refused a write for a reason retrying cannot change.
///
/// The data no longer satisfies the collection's rules, the record is gone, the
/// caller is not permitted, a unique value is taken. Retrying spends attempts to
/// learn what is already known.
class _TerminalRejection implements Exception {
  const _TerminalRejection(this.message, this.status);
  final String message;
  final int status;
  @override
  String toString() => message;
}

/// Whether the server's answer can change on a later attempt.
///
/// 403 counts as terminal even though a role change could later permit it. A
/// queue that holds writes indefinitely against a maybe is how a retry loop
/// becomes invisible — surfacing it lets an app retry deliberately.
bool _isTerminal(int status) =>
    status == 400 || status == 403 || status == 404 || status == 409;

class _MalformedWrite implements Exception {
  final String reason;
  const _MalformedWrite(this.reason);
  @override
  String toString() => reason;
}

class SyncEngine {
  final String baseUrl;
  final String publicKey;
  final CacheStore cacheStore;
  final WriteQueue writeQueue;

  /// Pulls a currently-valid user access token at sync time (refresh-aware) so
  /// replayed offline writes carry the user's identity instead of going up
  /// anonymously. Wired to KoolbaseAuthClient.validAccessToken.
  final Future<String?> Function()? accessTokenProvider;

  /// The user the current session belongs to.
  ///
  /// A queued write is only replayed under a session for the same user: the
  /// queue is per-device and outlives sessions, so replaying without this
  /// would attribute one user's offline work to whoever signed in next.
  final String? Function()? currentUserId;

  /// Called when the server rejects the session token itself.
  ///
  /// Background sync is the likeliest place to meet a dead session: the queue
  /// replays writes made while offline, potentially long after the session that
  /// made them stopped being honoured. Without this the pass burns a retry per
  /// write until each is dropped -- losing the data to an auth failure that has
  /// nothing to do with it.
  final Future<void> Function()? onSessionExpired;

  StreamSubscription? _connectivitySubscription;

  SyncEngine({
    required this.baseUrl,
    required this.publicKey,
    required this.cacheStore,
    required this.writeQueue,
    this.accessTokenProvider,
    this.currentUserId,
    this.onSessionExpired,
    http.Client? httpClient,
  }) : _http = httpClient ?? koolbaseHttp;

  /// Every replay goes through it: in an app, the session client; in a
  /// test, its fake (R124).
  final http.Client _http;

  // ─── Start auto-sync on reconnect ─────────────────────────────────────────

  void start() {
    _connectivitySubscription =
        Connectivity().onConnectivityChanged.listen((results) {
      final isConnected = results.any((r) => r != ConnectivityResult.none);
      if (isConnected) {
        debugPrint('[Koolbase] Network restored — syncing pending writes');
        syncPendingWrites();
      }
    });
  }

  void dispose() {
    _connectivitySubscription?.cancel();
  }

  // ─── Sync pending writes ───────────────────────────────────────────────────

  Future<void> syncPendingWrites() async {
    final writes = await writeQueue.getPending();
    final currentUser = currentUserId?.call();

    // Records whose chain stopped this pass, so later writes for them are held
    // rather than applied against a state their baseline does not describe.
    final blocked = <String?>{};
    // And records whose chain stopped in an EARLIER pass: a conflict waits for
    // a decision across restarts, and so must the writes behind it. Seeded
    // only from this pass's finds, the next pass replayed them against a state
    // their baselines never described -- each becoming its own conflict.
    // Deciding the conflict rebases and releases them.
    for (final c in await writeQueue.conflicts()) {
      if (c.recordId.isNotEmpty) blocked.add(c.recordId);
    }

    for (final write in writes) {
      if (write.recordId != null && blocked.contains(write.recordId)) {
        debugPrint(
            '[Koolbase] Holding ${write.id}: an earlier write for this record is unresolved');
        continue;
      }

      // A queued write belongs to the session that made it. The queue is
      // per-device and outlives sessions, so replaying under a different
      // token would attribute one user's offline work to another. Writes
      // with no recorded owner predate schema v3 and are never replayed.
      if (write.userId != currentUser) {
        debugPrint(
            '[Koolbase] Skipping queued write ${write.id}: not this session\'s');
        continue;
      }

      try {
        // Re-read immediately before sending. The pending list was fetched at
        // the start of the pass, so a write behind one that has already landed
        // still carries the revision it was queued with — and would replay
        // against a revision its predecessor has since superseded, conflicting
        // for a reason the user never caused.
        final current = await writeQueue.byId(write.id) ?? write;
        final applied = await _executeWrite(current);
        await writeQueue.remove(write.id);
        // Anything queued behind this for the same record was composed against
        // this write's result, and now knows the revision that result carries.
        if (write.recordId != null) {
          await writeQueue.advanceChainRevision(write.recordId!, applied);
        }
        // Invalidate cache for this collection so next read is fresh
        await cacheStore.invalidateCollection(write.collection);
      } on KoolbaseRevisionMismatchException catch (e) {
        // The record moved since this write was composed. Not a failure to
        // retry — retrying cannot help, and the retry counter would discard the
        // write after three passes, which is the silent loss this exists to
        // prevent. It becomes durable unresolved state instead.
        debugPrint(
            '[Koolbase] Conflict on ${write.id}: the record has changed');
        await writeQueue.moveToConflict(write, e);
        // Everything queued after this for the same record was composed against
        // the state this write would have produced. Replaying those now would
        // apply them against a state their baselines never described.
        blocked.add(write.recordId);
      } on _TerminalRejection catch (e) {
        // The server made a decision that a later attempt will meet again: the
        // data no longer satisfies the collection's rules, the record is gone,
        // the caller is not permitted, a unique value is taken. Retrying spends
        // attempts to learn what is already known; dropping loses a change the
        // user believes is saved. It waits, with what the server said.
        debugPrint('[Koolbase] ${write.id} refused: ${e.message}');
        await writeQueue.moveToRejected(write, e.message);
        // A refused add leaves its optimistic record behind, cached for a
        // record the server will not create. Left alone it renders as saved.
        // Removed from the record cache and from every cached list holding it
        // -- precisely, so a device still offline keeps its saved lists. The
        // conflict keeps the user's data and the server's verdict.
        if (write.operation == 'insert' && write.recordId != null) {
          await cacheStore.deleteRecord(write.recordId!);
          await cacheStore.removeFromQueries(write.collection, write.recordId!);
        }
        if (write.recordId != null) blocked.add(write.recordId);
      } on _MalformedWrite catch (e) {
        // Cannot succeed on any attempt. Retrying would burn the budget and
        // then drop it anyway; keeping it would hold it forever.
        debugPrint('[Koolbase] Discarding unreplayable write ${write.id}: $e');
        await writeQueue.remove(write.id);
      } on KoolbaseUnauthenticatedException {
        // The session is gone, so nothing else in the queue can succeed
        // either. Stop rather than spending a retry on every remaining write
        // against a token the server has already refused. onSessionExpired has
        // cleared the session; the queue is intact and replays after login.
        debugPrint('[Koolbase] Sync stopped: the session was rejected');
        return;
      } catch (e) {
        debugPrint('[Koolbase] Write sync failed for ${write.id}: $e');
        await writeQueue.incrementRetry(write.id);
        // Continue to next write — don't block the queue
      }
    }
  }

  // ─── Execute a single write against the API ───────────────────────────────

  /// Sends one queued write, returning the revision the record now carries.
  ///
  /// The revision matters to whatever is queued behind this for the same record:
  /// those writes were composed against this one's result and cannot know its
  /// revision until the server assigns it.
  Future<int?> _executeWrite(PendingWrite write) async {
    final payload = writeQueue.decodePayload(write);
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'x-api-key': publicKey,
    };
    final token = await accessTokenProvider?.call();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }

    switch (write.operation) {
      case 'insert':
        final res = await _http
            .post(
              Uri.parse('$baseUrl/v1/sdk/db/insert'),
              headers: headers,
              body: jsonEncode({
                'collection': write.collection,
                // The write's own id: generated at enqueue, identical on every retry.
                // Without it, an insert whose response was lost duplicated on replay —
                // the server had no way to recognise the repeat.
                'idempotency_key': write.id,
                'data': payload,
              }),
            )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode != 201) {
          throw await _classify(res, 'Insert sync failed');
        }
        return _revisionOf(res);

      case 'update':
        if (write.recordId == null) {
          throw const _MalformedWrite('update has no record id');
        }
        final res = await _http
            .patch(
              Uri.parse('$baseUrl/v1/sdk/db/records/${write.recordId}'),
              // E4a: the write's own id as its key, so an update whose
              // response was lost replays as a success instead of meeting its
              // own revision as a conflict on the next attempt.
              headers: {...headers, 'Idempotency-Key': write.id},
              // The revision the write was composed against. The server applies
              // the change only if the record still carries it, so nothing can
              // land between the client deciding the write is safe and the
              // server applying it. Replay is where this guarantee belongs:
              // hours may have passed since the user made the change.
              body: jsonEncode({
                'data': payload,
                if (write.baseRevision != null)
                  'expected_revision': write.baseRevision,
              }),
            )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode != 200) {
          throw await _classify(res, 'Update sync failed');
        }
        return _revisionOf(res);

      case 'delete':
        if (write.recordId == null) {
          throw const _MalformedWrite('delete has no record id');
        }
        final res = await _http
            .delete(
              Uri.parse(
                  '$baseUrl/v1/sdk/db/records/${write.recordId}${write.baseRevision != null ? '?expected_revision=${write.baseRevision}' : ''}'),
              headers: {...headers, 'Idempotency-Key': write.id},
            )
            .timeout(const Duration(seconds: 10));
        if (res.statusCode != 204) {
          // Already gone is what the write was asking for. Satisfied, not
          // failed.
          if (res.statusCode == 404) return null;
          throw await _classify(res, 'Delete sync failed');
        }
        return null;

      default:
        throw _MalformedWrite('unknown operation "${write.operation}"');
    }
  }

  /// Turns a failed response into the right kind of failure.
  ///
  /// A rejected session still clears it, since that is not about this write. A
  /// terminal refusal is separated from a retryable one so the loop can hold it
  /// rather than spending attempts on an answer that will not change.
  Future<Object> _classify(http.Response res, String fallback) async {
    final err = await koolbaseDataErrorNotifying(res,
        onSessionExpired: onSessionExpired, fallbackMessage: fallback);
    if (err is KoolbaseUnauthenticatedException) return err;
    // Changed elsewhere since the change was made (409 revision_mismatch):
    // itself, so syncPendingWrites records it as that conflict, with the
    // server's version it came with. As a plain terminal refusal it lost
    // both -- read as "refused", with nothing for keep-theirs to show.
    if (err is KoolbaseRevisionMismatchException) return err;
    if (_isTerminal(res.statusCode)) {
      return _TerminalRejection(err.message, res.statusCode);
    }
    return err;
  }

  /// The revision from a write response, when the body carries one.
  int? _revisionOf(http.Response res) {
    try {
      final body = jsonDecode(res.body);
      if (body is Map<String, dynamic>) {
        return (body[r'$revision'] as num?)?.toInt();
      }
    } catch (_) {}
    return null;
  }
}
