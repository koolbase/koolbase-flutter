## 12.66.0

* Sort by a Choice field's declared order (needs the API of 6 Dec 2026): KbSort.choices(field) orders records as the field's choices are declared, on the server, before paging. Undeclared values follow, then empty ones.
* Sections of KoolbaseCollectionList: sectionCollapsed hides a section's rows and keeps its header; sectionFooterBuilder builds what follows a section's last loaded row and is told how many of its rows are loaded, whether it is the last section loaded and whether the list has more to load; sectionsLeading is a widget above the first section.
* KoolbaseSectionHeader takes figures, endFigures, a note, and expanded with onToggle, which makes the whole header a control at least 48 high that says its state. With none of them it is drawn exactly as before.

## 12.65.0

* Derived values (needs the API with C6): KoolbaseAggregate takes derived, values the server works out from the request's measures, exactly and in one place, so an app does no arithmetic. KoolbaseDerived.difference, .ratio, .percentChange (a fraction: 0.25 is up 25%), .shareOfTotal and .changeFromPrevious. Each comes back in group.derived[name] as a KoolbaseDerivedValue: value, a decimal string, or a reason where there is none: no_value, zero_denominator, new (from 0 to above 0: show "New", never a percentage), no_change, no_prior_data.
* Comparison with the previous period: KoolbaseAggregate takes compare. KoolbaseCompare.day, .week, .month, .quarter and .year compare the period so far with the same elapsed span of the one before; .lastDays and .range compare with the same length just before. A timezone is required. Each group gains previousValues and previousExact; the result gains periods (the two windows, and partial), previousMatched, previousAccounting and hasPriorData.
* A request with derived or compare reads what the caller may read. It is never answered on a collection's wider Count rule.

## 12.64.0

* A field compared with another field (needs the API with C7): KbValue.field(name) is another field of the same record, as the value of a condition. KbField('stock').lt(KbValue.field('reorder_level')), KbField('delivered_at').onOrBefore(KbValue.field('due')), KbField('reviewer').neq(KbValue.field('created_by')). It works in lists, totals, charts and counts.
* What fits: number with number; a date with a date or a date and time; a choice with a choice of the same values; a user with a user or created_by; a reference with a reference to the same collection. Both fields must be declared; anything else is refused by the server with its usual query codes.
* A record missing either value never matches, for every operator including neq. Use isEmpty() to find those.
* incompatible_units is refused where the fields' roles say the amounts cannot be compared, such as two currencies. Nothing is converted.

## 12.63.0

* Exact totals (needs the API with C5): every aggregate value also comes as a decimal string in KoolbaseAggregateGroup.exact, computed without floating point. A sum of 0.10 and 0.20 is "0.30"; values holds the nearest double. Read money from exact and format the string; do not parse it to a double first. Empty against an older API.
* KoolbaseMeasure.sumProduct(field, by, as: ...) adds up the product of two fields over the records where both are numbers: amount times probability. byScale: 100 says by is a percentage stored 0 to 100.
* KoolbaseAggregateAccounting.skippedByField on a sumProduct: how many skipped records lacked a usable number in each of the two fields.
* Two new refusals to expect on totals over fields with a money role: mixed_currencies (amounts in more than one currency, neither grouped by the currency field nor filtered to one) and incompatible_units (the product of two amounts of money).

## 12.62.0

* Writes that run exactly once (needs the API with E4a idempotency): insert, upsert and batch, and a record's update and delete, take idempotencyKey:. One key per logical write, the same on every retry of it: the server runs the write once, a retry gets the original answer, and the same key with a different write is refused with code idempotency_key_reused. Without a key, nothing changes.
* Koolbase.db.mutate(operations, idempotencyKey: ...) runs operations atomically, exactly once, and returns a KoolbaseMutationResult: replayed: false with results when this call ran them, or replayed: true with outcome (what the original write did) and current (each record as it is now), never merged. A record you can no longer read comes back as {$id, readable: false} without values.
* The offline queue sends each queued update's and delete's own id as its key. An update whose response was lost now replays as a success instead of meeting its own new revision as a conflict.
* The README's install line is current again (it had stayed at 12.57.0).

## 12.61.0

* Conditional batches (needs the API with E4a): KoolbaseBatchOp.update(id, data, expectedRevision: n) and KoolbaseBatchOp.delete(id, expectedRevision: n) apply only if the record still carries that revision; a mismatch rolls back the whole batch with KoolbaseRevisionMismatchException. Without it, ops are unconditional, as before.
* KoolbaseRevisionMismatchException.readable: false when you may not read the record now. The server then withholds it and says only the revisions, so currentRecord is null. True when currentRecord carries it. Null from an older API. Revisions up to 2^53 - 1 travel exactly.

## 12.60.0

* KoolbaseCollectionList(firstPageOnly: true) shows the first page only: no Load more, and nothing loads as the end comes near (a dashboard's latest five, whose View all opens the whole list). Pull-to-refresh and live updates still re-read that page.

## 12.59.0

* Signed-in devices, named (needs the API with it): Koolbase.auth.listSessions() lists every device still signed in, not only those used in the last 15 minutes, this device first. Each KoolbaseSessionInfo also has device ("Chrome on macOS", "iOS 18.1"), lastActiveAt (its last renewal) and signedInAt. An older API sends none: "Unknown device", and createdAt for both times.

## 12.58.0

* What the app two-step setting allows (needs the API with it): MfaStatus from Koolbase.auth.mfaStatus() also has offered (false when the app does not offer two-step sign-in, so nothing can turn it on) and required (true when it is required, so nothing can turn it off). An older API sends neither: offered, not required.

## 12.57.0

* In-app admin (needs the API with in-app admin): `Koolbase.auth.admin` lets a signed-in app admin (the `app_admin` claim, given by the project owner in the dashboard) manage the app's people from inside the app: `members()`, `roles()`, `invite()`, `disable()`, `enable()` and `setRoles()`. Only roles the project marked "App admins can give it" can be given. Admins never change themselves or another admin. `setRoles` takes the member's `version` and throws `ClaimsVersionConflictException` when someone changed them in between. With two-step sign-in on, disabling, enabling and changing roles need `stepUpMfa` first (`RecentMfaRequiredException`). New exceptions: `NotAppAdminException`, `AppAdminSelfException`, `AppAdminTargetIsAdminException`, `RoleNotAssignableException`, `RoleValueNotAllowedException`, `MemberExistsException`.

## 12.56.0

* Location fields (needs the API with location fields): `KbField(name).within(lat, lng, km)` reads the records at most `km` from a point by great-circle distance, and `KbSort.near(name, lat, lng)` orders them nearest first, records with no position last. A location is stored as `{"lat": ..., "lng": ...}`; the server refuses any other shape.

## 12.55.0

* A Run preview the API would not serve raises `KoolbasePreviewException`, with a message a person can act on: "This preview has ended. Press Run in the Koolbase Designer for a new one." (`preview_not_live`), or "This preview can only use its own project's Koolbase key." (`preview_origin_mismatch`). Before, it surfaced as a bare permission error, and in payments as a session failure that signed the person out. Like a refused key, it never signs anyone out. Only Run previews meet it, never a published app.

## 12.54.0

* `VersionCheckResult.storeUrl`: where to send the person to update -- the store page set in the dashboard's version policy for the app's platform. Null when the app is up to date or no store page was set. Before, the server kept the store page but no app could read it.
* The version policy is the app's own platform's: the API now answers iOS with the iOS policy and Android with the Android one, falling back to All platforms. Before, every app was sent the newest policy whatever its platform. This is a server change: earlier SDK versions get the right policy too.
* `initializeForTesting` takes a `payload` and an `appVersion`, so a test can show its force-update screen.

## 12.53.0

* Messaging (R138): `registerToken` sends the signed-in person's session, so the API ties the device to them -- before, every registration was ownerless and sends to a user never reached their devices. It posts on the app's HTTP client, accepts `web` as a platform, and remembers the last token: signing in or out registers it again by itself. `initializeForTesting` sets messaging up on the test's client (device `test-device`). `userId` is kept but ignored (the API takes the owner from the session).

## 12.52.8

* A change refused on replay because the record changed elsewhere (409 `revision_mismatch`) is recorded as that conflict again, with the server's version that came with it. It was filed as a plain refusal: the conflict read "refused" instead of "changed elsewhere", and keeping the server's version had nothing to show.
* Keeping the server's version, or abandoning a conflict, puts the server's version in the device's saved copy and tells what shows the collection, so a shown record or list stops showing the discarded change -- offline too.

## 12.52.7

* `KoolbaseRecordView` follows the app's own writes to its collection, as `KoolbaseCollectionList` does: after an update it shows the device's saved copy at once (which holds the change, made online or queued offline), then the server's. Before, a shown record kept its old values until the screen was opened again -- a "Mark done" on a detail screen left it saying not done.

## 12.52.6

* `Koolbase.initializeForTesting(offline: true)` sets up the offline layer as an app's is, on an in-memory database: a write the network fails is queued and shown from the device's copy, and `Koolbase.db.syncPendingWrites()` replays the queue through the test's `httpClient`, so a widget test plays a server that accepts or refuses each change (a refused one becomes a conflict). Nothing listens for connectivity. `resetForTesting` closes it.
* `SyncEngine` takes an optional `httpClient` (the session client by default, as before). Nothing changes in an app.

## 12.52.5

* `Koolbase.initializeForTesting(httpClient:)` now sets up `Koolbase.storage` on that client: its API calls through the session client, an upload's bytes and a download through the client itself (lent, never closed). A widget test can play the storage server, hold an upload open and cancel it. Storage was unset before, so a test touching it failed.
* `KoolbaseStorageClient` takes an optional `httpClient` (every API call; the session client by default, as before) and `transferClient` (a new client per transfer; `http.Client()` by default, as before). Nothing changes in an app.

## 12.52.4

* `Koolbase.initializeForTesting` takes an optional `realtimeConnector`. With it, `Koolbase.realtime` is set up and opens its connection through that connector, so a widget test can play the realtime server: a `live` list or record subscribes through the SDK's own realtime client and follows what the test sends. Without it, realtime stays unset, as before. `resetForTesting` now disposes the realtime client.

## 12.52.3

* `Koolbase.initializeForTesting(httpClient:)` now answers `Koolbase.functions` through that client too (it was not set up, so a test calling a Function failed). `KoolbaseFunctionsClient` takes an optional `httpClient`.

## 12.52.2

* `KoolbaseCollectionList` that scrolls by itself loads its next page when the person nears the end, or at once when a page is too short to fill the list, as the Expo and web exports do. Load more stays at the end while there is more, for a page that failed. In a scrolling page (`scrollsWithPage`) Load more is still a button only.
* `insert`, `aggregate`, `upsert`, `deleteWhere` and `batch` now go through the database client's own HTTP client, as every other data call does. They called `package:http` directly, which skipped the session client: an insert made just as the access token expired failed as unauthorized instead of renewing the session and retrying, and those requests were missing from the request log. A test's `httpClient` fake is now asked for them too.

## 12.52.1

* `package_info_plus` 10 is allowed (`>=8.0.0 <11.0.0`). Before, an app could not add `geolocator` 14.0.3 or later beside Koolbase: its Linux plugin needs `package_info_plus` 10, so `pub get` failed. `PackageInfo.fromPlatform()` and the fields Koolbase reads are unchanged; an app on an older Flutter keeps resolving 8 or 9.

## 12.52.0

* `KoolbaseCollectionList(scrollController:)` and `KoolbaseFileList(scrollController:)`: a controller the app holds, so a "Back to top" can move the list -- vertical, sideways, grouped and empty alike (A2.3). The list never disposes a controller it was given. Null keeps its own, as before.

## 12.51.1

* `KoolbaseCollectionList`: a query that fails after the list subscribed -- the session ended, the network went -- no longer throws an uncaught error. Before the list has loaded it shows its error state; after, the records it shows stay.

## 12.51.0

* `Koolbase.initializeForTesting` wires the session as an app's is: auth runs on the given client with an in-memory session, and data requests go through the session client, so a refused request renews once and a refused renewal ends the session. A test can sign in, have the session end and sign out against a fake server while the SDK's own code runs.

## 12.50.0

- **`signInWithApple(authorizationCode:, client:)`** (A0 piece 6): pass the Apple credential's `authorizationCode`, and the server keeps the token it revokes when the account is deleted, as Apple asks. `client: 'web'` when the code came from Apple's web sign-in. Both optional; without them sign-in works as before, and that account's token can't be revoked.

## 12.49.0

- **`KoolbaseAggregateResult.fewerThan` and `KoolbaseAggregateGroup.fewerThan`** (#299): below the collection's count minimum the API does not say the number -- show "Fewer than N", never 0. Null when the number is said. Only a count that sees beyond what the caller may read, under the collection's Count rule.

## 12.48.0

- **`ResendCooldownException.retryAfter`** (#244): how long until another verification email may be sent, from the server's `Retry-After` -- as `@koolbase/js`'s `VerificationResendCooldownError.cooldownUntil`. Null when it did not say.

## 12.47.0

A rate-limited request says when to try again (#244).

- **`RateLimitException.retryAfter`**: how long until the server would take the request again -- its `retry_after`, or its `Retry-After` header -- for a countdown ("Resend in 7:42"). Null when it did not say. An emailed sign-in code that is refused for sending too many now carries it.

## 12.46.0

A list says how many rows it shows (#224).

- **`KoolbaseCollectionList(onRows: (rows) { ... })`**: null while the list loads, after a failed first load, and while a search is being answered with nothing yet to show; otherwise the number of rows shown, after `visible` (a search that matches nothing is 0). Called after the frame, only when the number changes. With `empty: (context) => const SizedBox.shrink()`, an empty list takes no space and something else on the screen -- its heading -- can follow it.

## 12.45.0

Totals take the typed filter. Same contract as @koolbase/* 12.34.0.

- **`KoolbaseAggregate(filter: KbWhere, timezone: ...)`**: the same tree a list's query takes (#165): and/or groups, ranges, dates, `KbValue.now()`. "Upcoming events" now counts exactly what the list shows; the server applies it inside the read rule.
- **One language per total**: `filter` with `where` (the list of filters) throws `ArgumentError` before anything is sent. Existing totals are sent exactly as before.

## 12.44.1

- **A list reloads when a chip changes, for real (#194)**: a query that reads the screen's state when called (as a Koolbase Designer export's does) is now compared with the query page one was last read with. In 12.44.0 it was compared with the previous builder, which by then read the new value too, so nothing reloaded.

## 12.44.0

A list follows its query (#194).

- **`KoolbaseCollectionList` and `KoolbaseCollectionGrid` read again when their query's filters change**: a chip chosen, a dropdown, screen state. Before, the query was taken once and a rebuild with new filters was ignored. The same filters in a new closure (every rebuild, a relative `KbValue.now()`) read nothing.
- **`KoolbaseCollectionController.setQuery(builder)`**: the same, for a controller you hold.
- **Test data**: a `KoolbaseTestData` query is keyed by its filters, as a real one is.

## 12.43.0

Search by meaning takes the typed filter (#173). Same contract as @koolbase/* 12.33.0.

- **`searchSemantic(filter: KbWhere, timezone: ...)`**: the same tree `filter()` takes on a query (#165): and/or groups, ranges, dates, `KbValue.now()` and the other server-resolved operands, the caller. Semantic, lexical and hybrid all apply it inside the collection's read rule, so "chill events" can be searched within upcoming events only.
- **Time zone**: the device's IANA zone unless one is named, as for queries.
- **One language per search**: `filter` with `where` (the map of equals) throws `ArgumentError` before anything is sent. Existing searches are sent exactly as before.
- **Refusals** arrive with the same codes as a query's (`query_invalid`, `query_field_untyped`, `query_timezone_invalid`, ...).

## 12.42.0

Typed queries (#165): filters with and/or groups, ranges and dates, and sorts by a field's declared type. Same contract as @koolbase/* 12.32.0.

- **`filter(KbWhere)`**: a tree of conditions. `KbWhere.and` / `KbWhere.or` group them, up to 3 deep. `KbField(name)` gives the operators: `eq`, `neq`, `gt`, `gte`, `lt`, `lte`, `contains`, `startsWith`, `isIn`, `notIn`, `between`, `before`, `after`, `onOrBefore`, `onOrAfter`, `on`, `isEmpty`, `isNotEmpty`, `isTrue`, `isFalse`. The server checks each against the field's declared type and runs the filter after the collection's read rule, so a filter only narrows what the caller may read.
- **Operands the server resolves**: `KbValue.now()`, `startOfToday()`, `startOfTomorrow()`, `startOfWeek()`, `startOfNextWeek()`, `startOfMonth()`, with an offset, and the signed-in caller, `KbValue.callerUserId()` / `KbValue.callerClaim(name)`, read from the session, never from the app.
- **`sort([KbSort.desc('featured'), KbSort.asc('starts_at')])`**: up to 3 fields, typed by the declaration, empty values last both ways, ties broken by the record's id.
- **Time zone**: relative times and `on` resolve in the device's IANA zone (`flutter_timezone`), or the one named with `timezone('Europe/London')`.
- **One language per query**: combining `filter`/`sort` with `where(isEqualTo:)`/`orderBy` throws `ArgumentError` before anything is sent. Existing queries are sent exactly as before.
- **Refusals** (`query_invalid`, `query_too_complex`, `query_operator_invalid`, `query_field_untyped`, `query_timezone_invalid`, `query_caller_path_invalid`, `query_sort_invalid`, `query_sort_untyped`) arrive as `KoolbaseValidationException` with the code.
- **Caching**: a typed query is its own cache entry and its own stream.

## 12.41.0

A failed Koolbase request leaves a trace in a debug build (#169). Same contract as @koolbase/* 12.31.0.

- **Debug log of failed requests**: in a debug build (`kDebugMode`), every Koolbase request that fails as the caller receives it prints one line, `[Koolbase] POST /v1/sdk/auth/email/code -> 401 invalid_public_key: ...`: the method, the path, the status and the server's reason. Never the host, the query, a header, the key, a token or the request body. A 401 that renewing the session answers is not printed. Release builds print nothing.
- **Covered**: data, Functions and fiscal (the shared session client), auth (its own client), and flags and config.
- **README**: the install line names the current version again (12.40.0 shipped naming 12.39.0).
- **Tested**: the line carries the method, path, status and reason and none of the key, token, query, host or body; a success prints nothing; the caller still reads the whole response.

## 12.40.0

A refused app key is reported as the setup problem it is, never as a wrong password and never by signing the user out (#168, #169). Same contract as @koolbase/* 12.30.0.

- **`KoolbaseInvalidPublicKeyException`** (`invalid_public_key`, 401): the app's Koolbase key is unknown or revoked, or its project is deleted or not ready. The API answers this on any route since #169. It is deliberately not a `KoolbaseUnauthenticatedException`, so it never clears the session; `KoolbaseError` files it under `server`, as other misconfigurations, with `invalid_public_key` as the raw code.
- **Behaviour change**: a sign-in call's 401 without a recognised code used to become `InvalidCredentialsException` ("Invalid email or password"), whatever the cause. It is now a generic `KoolbaseAuthException` carrying the server's reason. A refresh's 401 is still a session that expired. The API sends `invalid_credentials` whenever a password is wrong.
- **Covered surfaces**: auth (with Apple and Google sign-in), data, storage, Functions and fiscal.
- **Tested**: the code maps to its exception on each surface; a data 401 for the key does not sign anyone out, and any other data 401 still does.

## 12.39.0

Errors the API added in #161 and #162 arrive as their own exceptions, not generic ones. Same contract as @koolbase/* 12.29.0.

- **`KoolbaseServiceUnavailableException`** (`placement_unavailable`, 503): the project's database could not be reached just now; nothing was read or written. `retryable` is true. Any request can meet it: a query, an upload, a sign-in.
- **`KoolbaseAutoEmbeddingManagedException`** (`auto_embedding_managed`, 409): the vector field is filled by automatic embedding, so `setVector`, `deleteVector` and text sent for it are refused. Write the record's fields; the vector follows.
- **`KoolbaseReembedConfirmationRequiredException`** (`reembed_confirmation_required`, 409): a change to a field's embedding would embed the collection again. `estimate` carries the records, estimated input tokens, provider, model and who is billed; send the change again with `confirm_reembed: true` to make it.
- **`KoolbaseEmbeddingModelUnsupportedException`** (`embedding_model_unsupported`, 400): a model Koolbase does not offer, one shut down by its provider, or a size it cannot store.
- **Behaviour change**: a `placement_unavailable` 503 used to arrive as a generic `KoolbaseDataException` or `KoolbaseStorageException`. It is now the shared `KoolbaseServiceUnavailableException` (like `KoolbasePlanLimitException`), so `on KoolbaseDataException` no longer catches it; catch `KoolbaseException` for every SDK failure.
- **Tested**: each code maps to its exception and reports itself, in the database, storage and auth mappings; the estimate rides along.

## 12.38.0

A search the server cannot run never replaces the list (#160).

- **`KoolbaseCollectionList(search:)`**: when the server cannot answer the search (offline, say), the list shows `visible`'s matches among the records loaded under a line saying so, with a retry -- no longer the error slot in place of the list. When it refuses the search (a `field_search` it will not take, as when the collection's fields changed since the app was built), or the search is wider than it takes (a Choice matching more than 100 values, text over 100 characters), the list is read unsearched and `visible` filters it, under a line saying so; the server is not asked again while the list lives.
- **`KoolbaseCollectionController.searchLoadedOnly`**: true while the search is not run on the server, so `records` are the list unsearched for the app to filter.
- **Tested**: refused -- the list unsearched and not asked again, on a search and a first load; too wide -- not sent, a narrower one is; the widget's line and retry, never the error slot.

## 12.37.0

Search on the server (#160).

- **`KoolbaseQuery.fieldSearch(KoolbaseFieldSearch(text:, fields:, choices:))`**: records whose named text fields contain the text, ignoring case, inside the read rule and the filters and before the page -- so the total and every page are of the matches. A Choice field is searched by its labels (`KoolbaseChoiceSearch(field:, values:, listed:)`: the values whose label matches, and every value it declares). A searched query always asks the server and is not kept as the query's offline copy. Needs the API with `field_search`.
- **`KoolbaseCollectionList(search:)`**: the list shows the search's matches, page after page. Changing it keeps the list and searches again once the typing pauses (250 ms); the newest search wins. Until the server answers, `visible` filters what is loaded as a preview under a thin progress bar, and an empty preview shows the loading slot, not the empty one. A search the server cannot answer shows the error slot, with a retry. `KoolbaseCollectionController.setSearch`, `searching`, `searchError`, `retrySearch`.
- **`KoolbaseTestData`** answers a search as the server matches it.
- **Tested**: the request, debounce, newest wins, replaced not merged, paging inside the search, the error and its retry, the widget's preview.

## 12.36.0

The profile photo as a file.

- **`KoolbaseUser.avatar`** (`KoolbaseAvatarFile`: `bucket`, `path`): where the photo is stored, when it is one of the user's files. Read it like any stored file -- in one of the project's image presets (`getDownloadUrl(..., preset:)`, `publicUrlFor(..., preset:)`), and signed when the bucket is private. Kept with the persisted session.
- **`updateProfile(avatar:)`**: sets the photo to a file the user uploaded -- the bucket and the path the upload returned. A file someone else uploaded is refused. `avatarUrl` then follows it: a public bucket's permanent link, null for a private one. **`removeAvatar: true`** removes the photo. One of `avatar`, `avatarUrl` or `removeAvatar` at a time; setting `avatarUrl` stops the photo being a file.
- **Tested**: read and kept, absent when there is none, what updateProfile sends.

## 12.35.0

The signed-in user's claims (#155b).

- **`KoolbaseUser.claims`** and **`claim(key)`**: the trusted claims this user may read about themselves -- a role, an organisation -- only the keys the project's owner made readable by the user (Auth -> Claims -> a definition's "Readable by the user"). Null when there are none. On every session and on `getCurrentUser()`; a changed role arrives on the next refresh. Kept with the persisted session.
- **Tested**: read from the server's user, kept through `toJson`, absent when there are none.

## 12.34.0

Presets for private buckets (#146).

- **`getDownloadUrl(..., preset:)`**: names one of the project's image presets. An image's current version is given sized as the preset says -- a private bucket's as a signed address good for an hour, issued after the bucket's rules let this person see the file. Anything not an image is given as it is.
- **Tested**: the preset sent when given, none when empty.

## 12.33.0

Image presets for stored files (#146).

- **`publicUrlFor(..., preset:)`**: names one of the project's image presets (Storage → Presets). The URL is the named-preset form, `cdn.koolbase.com/p/{project}/{preset}/{bucket}/{path}`, sized at the edge as the preset says; a transform is not used with it. Public buckets only, as presets are.
- **Tested**: the preset URL with an encoded path, and an empty preset as none.

## 12.32.0

Malware scanning (storage S6) and declared-field codes (#116, #117).

- **`KoolbaseStorageMalwareException`** (`malware_found`): an upload refused because malware was found in it. Nothing of it was kept; the message names what was found.
- **`KoolbaseStorageQuarantinedException`** (`quarantined`, 423): a file found to contain malware after it was stored. No link is given for it.
- **`KoolbaseFieldProblem.code`** may also be `too_small` or `too_large` (a number outside its declared minimum or maximum) and `user` (a user field given something that is not a user's id).
- **Tested**: both codes map to their exceptions, and 423 without a code to quarantined.

## 12.31.0

Several uploads in a queue (storage S4).

- **`KoolbaseUploadQueue`**: `add([KoolbaseQueueFile(bucket:, path:, bytes:)])` returns ids; `items` (each with its own `status`, `progress` and `error`), `progress`, `running`, `done`, `failed`; `cancel(id)`, `cancelAll()`, `retry(id)`, `clearFinished()`, `whenIdle()`. A `ChangeNotifier`, for an upload list with a row per file.
- Three at a time unless set, in the order added; each file is its own upload task, so a large one still goes in parts.
- A queued file cancelled never starts; one uploading stops; once verifying it lands or fails on its own. A failed or cancelled file can be tried again, from the start. A failure never stops the others.
- `progress` is the files' average, a cancelled one left out.
- **Tested**: order and three at a time, each state, a failure and its retry, the three cancels, the average, `cancelAll`, `whenIdle`, `clearFinished`, nothing after dispose.

## 12.30.0

One file's details (storage S4).

- **`KoolbaseFileView(bucket:, path:, builder:)`**: one file's details -- name, size, type, dates, who uploaded it, its permanent link while the bucket is public -- for a file detail screen. `loading`, `notFound` and `error` (with a retry) are slotted, as on `KoolbaseRecordView`. Its data half is **`KoolbaseFileController`**.
- An empty path is not found, with no request. Not found is not an error: a file you may not view is answered as not found too.
- **Shows changes by itself**: after an upload, delete, move, metadata change or restore made through the SDK in its bucket, the file is read again -- deleted or moved away, it is not found; replaced, it shows its new size.
- Stale beats blank: a failed refresh keeps the file shown; an answer a later load superseded is dropped.
- **Tested**: the request, not found, a failed first load and a failed refresh, a late answer, the reloads (and none after dispose), and the widget's loading, file, not found and error with its retry.

## 12.29.1

- **A file's path is encoded** in the address of `getDownloadUrl`, `listVersions`, `getVersion`, `restoreVersion` and `purgeVersion`. A name with "&", "#", "+" or "%" in it -- "Q&A.pdf", "C#.txt", "1+1.png" -- asked for a different file or none.
- **Tested**: each of those requests carries the path as it is.

## 12.29.0

A bucket's files as a list (storage S4).

- **`KoolbaseFileList(bucket:, itemBuilder:)`**: the files the signed-in person may view, a page at a time, with pull to refresh and Load more; `prefix`, `sort`, `descending` and `limit` choose which and in what order; `loading`, `empty` and `error` (with a retry) are slotted, as on `KoolbaseCollectionList`. `scrollsWithPage` for a list inside a scrolling page. Its data half is **`KoolbaseFilesController`**.
- **Lists reload by themselves** after an upload, delete, move, copy, metadata change or restore made through the SDK in their bucket.
- Stale beats blank: a failed refresh or Load more keeps what is shown; a file is never shown twice.
- **`KoolbaseFileInfo.toMap()`**: a file's fields by name.
- **Tested**: page one and the next by cursor, a file the next page repeats shown once, a failed first load and a failed refresh, an answer a later load superseded dropped, reloads after a delete, a move between buckets and a copy (and none after dispose), and the widget's loading, rows, Load more, empty and error with its retry.

## 12.28.0

Large uploads in parts, resumable; downloads you can follow (storage S3).

- **A file over 16 MiB goes up in parts** (`KoolbaseStorageClient.multipartThreshold`): three at a time, each to its own link. A part that fails for a passing reason is sent again, up to four times; an expired link is renewed. `upload`, `uploadBytes` and `startUpload` choose this themselves; progress is the bytes of the whole file.
- **Resume**: a failed upload keeps the parts that arrived. `task.uploadId` (set once it begins) resumes it with `storage.resumeUpload(bucket:, uploadId:, bytes:)`, for a day, sending only what is missing -- after the network returns or the app restarts. Cancelling abandons it.
- **`storage.downloadBytes(bucket:, path:, onProgress:)`**: a file's bytes, reported as they arrive.
- **`KoolbaseUploadIncompleteException`** (`missing`). Needs the Koolbase API from October 2026.
- **Tested**: parts a few at a time, a dropped part retried, an expired link renewed, a failing part failing the upload with its id kept, the resume sending only what is missing, another file refused, a cancel abandoning it, and a download's progress.

## 12.27.0

Move and copy a file (storage S1b).

- **`storage.move(bucket:, from:, to:, toBucket:)`** and **`storage.copy(...)`**: within a bucket or into another, without uploading again. The bucket's rules decide (a copy needs view on the file, a move needs delete on it; both need upload at the destination, whose limits apply as to an upload). The destination must be free. Within one bucket a move keeps the file's kept versions. A copy is the caller's file; a moved file keeps its owner.
- **`KoolbaseStorageFileInUseException`** (`field`, `records`): a move refused while records point at the file; change them first, or copy it. **`KoolbaseStorageNameHasHistoryException`**: a move to a name a deleted file's kept versions still use. Needs the Koolbase API from October 2026.
- **Tested**: each request, the file that comes back, and the refusals.

## 12.26.0

Uploads you can follow and cancel, and a bucket's files (storage S1).

- **`storage.startUpload`** returns a `KoolbaseUploadTask`: `progress` (a stream of `KoolbaseUploadProgress`: `pending`, `uploading` with `bytesSent` of `bytesTotal`, `verifying`, then `completed`, `failed` or `cancelled`), `cancel()` until the server begins checking the bytes, and `result`. Only `completed` means the file can be referenced from a record. On iOS and Android the bytes are reported a chunk at a time; on the web the browser sends them in one piece, so progress moves from 0 to the total there.
- **`upload` and `uploadBytes` take `onProgress`.** The confirm now names its upload (`upload_id`), so it takes exactly the bytes this upload sent.
- **`storage.listFiles`**: a page of a bucket's files you may view -- the bucket's view rule is checked on every file -- with `prefix`, `limit`, `sort` (`KoolbaseFileSort`) and `descending`; pass `nextCursor` back for the next page. **`storage.getFileInfo`**: one file's details, with its permanent link while the bucket is public.
- **Typed errors**: `KoolbaseUploadCancelledException`, `KoolbaseStorageNetworkException`, `KoolbaseUploadNotFoundException`, `KoolbaseStorageBusyException` (retry shortly), `KoolbaseStorageInvalidCursorException`, `KoolbaseStorageSignInRequiredException` (nobody signed in; not a session that ended). Needs the Koolbase API from October 2026.
- **Tested**: progress through every state with the bytes rising to the total, a cancel mid-transfer confirming nothing, a listing's query and page, and each new error.

## 12.25.0

- **Retry shows that it is working (#97).** When a list, grid or record view's first load fails, its default view's Retry now turns into a spinner and "Retrying…" while it runs (for at least 0.6 s, so a retry that fails at once is still seen), and can't be tapped twice. One that fails again says "Still couldn't load. Check your connection, then try again." A retry that works shows the records at once. `KoolbaseCollectionGrid` showed the raw error text there; it now shows the same view. A failed retry keeps its newest error on the controller.
- **Tested**: the spinner while a retry runs, the second tap ignored, the message after a failed retry, a list that fails twice then loads, and the grid's view.

## 12.24.0

- **`storage.uploadBytes`: upload a file's contents (#107B).** For a file with no path on disk -- the web, where a picked file is bytes -- `uploadBytes(bucket:, path:, bytes:)` does what `upload` does, with the same rules (no overwrite unless asked, metadata, the content type from the path) and the same `UploadResult`. `upload(file:)` now reads the file and calls it.
- **Tested**: the bytes sent to the upload address with their content type, the confirmation and the result, and a refused upload throwing as `upload` does.

## 12.23.0

- **A refused write says which fields (#107B).** A write that does not fit its collection's declared fields throws `KoolbaseValidationException` with `fields`: a `KoolbaseFieldProblem` per field, with the field, a stable `code` (`required`, `not_declared`, or what the field expects: `text`, `number`, `whole_number`, `boolean`, `date`, `datetime`, `choice`, `file`) and the English `problem` for developers. A form can now show each under its own input, in its own words. `KoolbaseError.from` carries them as `details['fields']` (field and code only). Needs the Koolbase API from October 2026; from an older server `fields` is empty, as before.
- **Tested**: the fields read from a refusal, an older refusal without codes, malformed entries skipped, a refusal with no fields unchanged, and `KoolbaseError` details.

## 12.22.0

- **A record a list showed opens at once, on the web too (#103).** `getSaved()` -- what `KoolbaseRecordView` shows while it asks the server -- now also answers from the records this app has read while it runs, kept in memory, when there is no offline copy. The web build has no offline storage, so a detail screen opened from a list started on a loader every time. Kept per user and cleared on sign-out; at most 500; an older copy never replaces a newer one; never used as an offline edit's baseline.
- **Tested**: a listed record there at once without a request, another person on the same device never seeing it, a record read by id kept too and never replaced by an older copy, sign-out clearing it, and the oldest going first when full.

## 12.21.0

Sessions that last, and end cleanly (#96, #104).

- **A restart asks the server.** `restoreSession()` checks a saved session whose token has not expired yet, instead of trusting it. A session ended on the server (signed out elsewhere, revoked) restores as `RestoreResult.expired` and the saved copy is removed, so the app opens signed out. No network restores as `offline` and keeps the session.
- **A refused request renews the session and goes again.** Database, storage, functions, sync and fiscal requests that the server refuses as unauthenticated renew the session once and are sent again with the new token; the caller never sees it. Hours-old sessions no longer leave every list failing until the person signs out and in.
- **Only a refused renewal ends a session.** No network, or a server error, keeps it: the request fails and the session is renewed when the network returns.
- **`lastSignOutReason`**: `KoolbaseSignOutReason.signedOut` when the person signed out (or deleted the account), `sessionEnded` when the session ended on its own. An app says "Your session ended" only for the second.
- **Two copies of an app renewing at once** (two tabs, an app and its preview) share the winner's session instead of being signed out. Needs the Koolbase API from October 2026.
- **Tested**: restart after signing out, a revoked session, a good session, offline, a server error, an expired token renewed, a refused request renewed and sent again, a refused renewal signing out, no network keeping the session, and two tabs.

## 12.20.0

- **Sections: `KoolbaseCollectionList(groupBy: ...)`.** Give each record a section key, such as its day or its status, and the list puts a header above each run of records with the same key. While the list scrolls by itself the current header stays pinned at the top until the next one pushes it away; with `scrollsWithPage` the headers sit inline. Records from Load more join the last section when they share its key. Separators are drawn between rows of a section, never around a header. Sort the query by the same field: an unsorted list repeats a header wherever its key comes back. Vertical lists only.
- **`sectionHeaderBuilder`** builds a header from its key; the default is the new **`KoolbaseSectionHeader`**: small muted text on an opaque background, announced as a heading.
- **Needs Flutter 3.24 or later** (was 3.10), for pinned headers.
- **Tested**: a header above each run, a returning key starting a new section, Load more rows joining the last section, separators within sections only with their indexes, the header pinned while its section scrolls and pushed away by the next, inline headers in a scrolling page, the header builder, padding, and lists without `groupBy` unchanged.

## 12.19.0

- **Horizontal lists: `KoolbaseCollectionList(scrollDirection: Axis.horizontal)`.** Rows sit side by side at their own width, each as tall as the tallest, so the list needs no height, even inside a scrolling page. It scrolls sideways; the next page loads as the end comes near, and Load more stays as the last item. The default separator is a `VerticalDivider`, between rows only. `scrollsWithPage` and pull-to-refresh are vertical and do not apply. Rows must be able to say their height (a card, a column, a sized image; not a scrollable). Vertical stays the default.
- **Tested**: side by side and stretched to the tallest, inside a scrolling page with no height, separators between rows only with their indexes, Load more last, the next page on scrolling near the end, the empty slot, and vertical unchanged.

## 12.18.0

Offline observability: what an app needs to show offline state honestly. Same contract as `@koolbase/*` 12.14.0.

- **`Koolbase.connectivity`** -- `KoolbaseConnectivityState.unknown | online | offline`, with `state` and `changes`. Whether the device reports a connection: a hint, not a promise the server is reachable. `unknown` until the platform first answers, so an app neither flashes "offline" nor runs online-only logic on a guess.
- **`watchPendingWrites()` follows sign-in and sign-out.** It re-reads for the new user (or reports signed out) instead of waiting for the queue to change. `db.sessionChanged()`, wired to auth by `Koolbase.initialize`.
- **Saved-first record views.** `db.doc(id).getSaved()` returns the device's saved copy (with changes queued on this device applied) without the network. `KoolbaseRecordController` shows it at once with `isSaved` true while the server is asked: success replaces it (`isSaved` false), failure keeps it, not found is notFound. Opening a record offline now shows the saved copy instead of an error.
- **Saved lists follow offline changes.** An offline add, edit or delete updates the saved lists in place -- an offline add used to drop them entirely -- and an open list that cannot reach the server shows that saved copy (`isFromCache` true) instead of staying as it was.
- **Fix: a second offline edit no longer drops fields.** A record with queued edits was projected from the edits alone, so a second offline edit lost every field neither edit touched until the next sync.
- **Tested**: connectivity, per-user watching across a session change, the chain projection, getSaved, saved lists after an offline add/edit/delete, the open-list fallback, and saved-first in each outcome.

## 12.17.1

Offline correctness fixes.

- **An offline add keeps one id.** The id the app is given is now the id the record is created under when it syncs. Before, the server created the record under a different id, so an offline edit to a record added offline was sent to an id that did not exist and refused. (The same fix the JS SDK made earlier.)
- **A refused offline add no longer lingers.** When the server refuses an add made offline, the record is removed from the device's saved record and saved lists; the conflict keeps the user's data.
- **Writes held behind a conflict stay held.** Later queued changes to a record with an undecided conflict now wait across sync passes and restarts, instead of each becoming its own conflict on the next pass.
- **Tested**: the queued add's id, an add-then-edit chain replayed onto one id, the refused add leaving the saved copies, and a held write on a later pass.

## 12.17.0

- **Realtime for signed-out visitors.** With nobody signed in, live lists and live record views on a collection anyone can read (read rule `public`) now update live: the SDK connects with the project's public key. Any other collection behaves as a normal list or view until a user signs in. Needs the Koolbase API from 2026-10-04 or later. Same contract as `@koolbase/*` 12.13.0.
- **Follows sign-in and sign-out.** Signing in, signing out or switching user replaces the realtime connection with one for the new session and resubscribes everything; a token refresh for the same user changes nothing. `KoolbaseRealtimeClient.sessionChanged()` does this; `Koolbase.initialize` wires it to `authStateChanges`.
- **Never public-only by mistake.** Signed in without a usable token right now, or a token that fails to refresh: the SDK tries again later, as before, rather than drop to public-only.
- **Tested.** The public-key connection and its messages, events reaching listeners, no fallback while signed in, sign-in and sign-out replacing the connection, a refresh keeping it, nothing opened with nothing listening, and a session change while the token is on its way.

## 12.16.0

- **Live record views: `KoolbaseRecordView(..., live: true)`** (also `KoolbaseRecordController(live: true)`). When Koolbase realtime reports a change to THIS record, it is read again silently -- no `refreshing` state -- and a burst of changes within 250 ms is one read. When it is deleted, the view shows not-found at once, and a read still in flight is dropped. Changes to other records in the collection are ignored: no extra reads. Same contract as `@koolbase/*` 12.12.0.
- **One connection.** Live records and live lists share the app's single realtime connection (12.15.1).
- **Needs a signed-in user**, as realtime does; until there is one -- or before Koolbase is initialized -- a live record view behaves as a normal one. With no id there is nothing to follow and nothing subscribes. Without the option nothing changes.
- **Tested** through a realtime seam (`liveEvents`): a silent re-read on a change, other records ignored, one read for a burst, a delete at once and without a read, a delete dropping a pending re-read, no subscription unless live or without an id, and dispose unsubscribing and cancelling.

## 12.15.1

- **Realtime subscriptions are counted exactly.** Two listeners on one collection -- a live list and a live grid on the same screen -- were counted twice but cancelled once, so the collection was never unsubscribed and its events kept arriving after both had gone. A collection is now subscribed while its stream has a listener and unsubscribed when the last one leaves, however many share it.
- **An unused connection closes.** When the last listener leaves, the connection closes after a moment (`idleGrace`, 1 s). A listener back within it -- navigating back to a screen -- keeps the same connection; one after it opens a fresh one. Nothing reconnects without a subscription. Same contract as `@koolbase/*` 12.11.1.
- **Sturdier.** A token that throws no longer leaves the client stuck connecting; if everyone left before the token arrived, nothing is opened.
- **Tested** through a connection seam (`connector`), without a server: one connection for many listeners, unsubscribing only when the last listener leaves, the close after the moment, reuse within it, a fresh connection after it, nothing opened for nobody, and recovery from a failed token.

## 12.15.0

- **Live lists: `KoolbaseCollectionList(..., live: true)`** and `KoolbaseCollectionGrid(..., live: true)`
  (also `KoolbaseCollectionController(live: true)`). When Koolbase realtime reports a record
  created, updated or deleted in the collection, the list re-reads its first page from the network,
  silently -- no `refreshing` state -- and a burst of changes within 250 ms is one read. The list's
  own query is what re-runs, so filters, order and read rules stay exactly right. A failed re-read
  keeps what is shown. Same contract as `@koolbase/*` 12.11.0.
- **Needs a signed-in user**, as realtime does. Until there is one -- or before Koolbase is
  initialized -- a live list behaves as a normal list. Without the option nothing changes.

## 12.14.0

- **Live lists refresh after `doc(id).update` and `doc(id).delete`.** Every open query on the
  record's collection re-runs in the background, as it already did after `insert`, `upsert`,
  `batch` and `deleteWhere`; before, an update or delete through a document reference left every
  list showing that collection stale until it was reloaded. A delete of a record never read on
  this device refreshes every open query rather than guessing its collection
  (`refreshAllCollectionStreams`).
- **A refused conditional write refreshes too.** When `update` or `delete` with
  `expectedRevision` is refused because the record changed (`KoolbaseRevisionMismatchException`),
  the collection's open queries re-run, so the list already shows the newer data.
- **Release notes.** Version headings in this changelog are now `##`, which the release workflow
  reads; with `#` every GitHub release since the workflow began had empty notes.

## 12.13.0
- **`KoolbaseCollectionGrid`** works inside a scrolling page: its empty state fills a height
  only when there is one (it threw "BoxConstraints forces an infinite height"), and
  **`scrollsWithPage: true`** lays the cells out at their natural height with Load more below
  them, as the list's page mode does. The grid now renders from `KoolbaseTestData` too.

## 12.12.0
- **`KoolbaseTestData`** (`package:koolbase_flutter/testing.dart`): records supplied to
  `KoolbaseCollectionList` and `KoolbaseRecordView` in widget tests, so a screen can be
  pumped populated. It replaces only the data source; controllers, paging, states and
  rendering are the production code. Lists page like the server (limit, offset, exact
  total); an unknown record id is not found, as the API answers. Testing and
  certification infrastructure, not a local-data API.

## 12.11.0
- **`KoolbaseCollectionList(scrollsWithPage: true)`**, for a list inside a scrolling page.
  The rows lay out at their natural height and the page does the scrolling; Load more
  stays a row; pull-to-refresh belongs to the page, so the list adds none. Without it,
  a list with records inside a scrolling column cannot size itself ("Vertical viewport
  was given unbounded height"). The default is unchanged.

## 12.10.0
- **`KoolbaseRecordView`: one record by id, as a scope.** Hands the record to
  `builder`, which returns the caller's own widget: it adds no scrolling or
  layout, the way a list row's children read their record. `loading`,
  `notFound` and `error` are slotted, with defaults. `notFound` covers a missing
  id, a record that does not exist, one this user may not read (the API does not
  tell them apart) and a record from a different collection. A changed `id`
  starts a new load, so the same detail route opened for another record never
  shows the previous one.
- `KoolbaseRecordController`: the same without the widget. A failed refresh
  keeps the record shown.

## 12.9.0
- **Analytics is now off by default.** Pass `analyticsEnabled: true` in
  `KoolbaseConfig` to send events. While it is off, `Koolbase.analytics` calls do
  nothing (the first logs how to turn it on), so apps that track events, and
  `KoolbaseNavigatorObserver(client: Koolbase.analytics)`, keep working.
- `KoolbaseError.userMessage`: a short message that is safe to show to people for
  network errors ("We can't connect right now. Check your connection and try
  again."), alongside the detailed `message` for developers. On the web, the
  network error's message also names the page's address and Trusted Origins.
- `Koolbase.db.invalidate(collection)` forgets cached query results for a
  collection, so the next query waits for the server.

## 12.8.0
- **Two-step sign-in (MFA).** Every sign-in method now throws
  `MfaRequiredException` carrying a `challengeToken` when the person's account
  has an authenticator on — including phone, Google and Apple, whose error
  parsers all map it (a source test now enforces this for any parser added
  later). `verifyMfa(email: …, code: …)` and `verifyRecoveryCode(challengeToken:
  …, code: …)` finish sign-in and store the session.

  For managing MFA: `enrollMfa()`, `confirmMfaEnrollment(code)`, `mfaStatus()`,
  `stepUpMfa(…)`, `disableMfa()`, and `regenerateRecoveryCodes()`. Six new
  exceptions — `MfaRequiredException`, `RecentAuthRequiredException`,
  `RecentMfaRequiredException`, `MfaAlreadyEnabledException`,
  `MfaEnrollmentNotFoundException` and `MfaNotEnabledException` — each
  registered in the error-code fidelity suite.

## 12.7.0
- **Sign in with an emailed code.** `requestEmailCode(email)` sends a
  six-digit code; `signInWithEmailCode(email: ..., code: ...)` signs in and
  stores the session exactly as `login` does. No password needed.

  An unknown address becomes an account only while the project accepts
  sign-ups, checked at the moment of sign-in. Each code works once and allows
  three attempts. `requestEmailCode` resolves the same way whether or not the
  address has an account, so it cannot be used to check who is registered.

  A project can switch this off; requests then throw
  `EmailCodeDisabledException`. The OTP exceptions phone sign-in already uses
  — `OtpInvalidException`, `OtpExpiredException`, `OtpMaxAttemptsException` —
  now come from the shared mapping, so every path that returns them throws the
  class an app catches.

- **Reference errors are catchable.** `KoolbaseReferenceInvalidException`,
  `KoolbaseReferenceInUseException`, `KoolbaseDanglingReferencesException`
  (carrying the offending records) and `KoolbaseCollectionReferencedException`,
  for collections with declared references.

## 12.6.0
- **`UploadResult` exposes `path` and `publicUrl`**, not only a signed
  `downloadUrl`.

  `downloadUrl` is signed and expires, so persisting it produces a broken
  image later. What to persist instead depends on the bucket: `path` for a
  private bucket (display it through the storage client), `publicUrl` for a
  public one — a stable CDN URL, null for a private bucket.

  `UploadResult` also carries the `bucket` the object went to, which
  `publicUrl` needs. `upload()` always sets it; the field is nullable only so
  existing constructors keep compiling.

  Found through the Designer: its exporter reads upload-result fields by
  name, so a binding to an upload's `path` emitted code that did not compile.

## 12.5.0
- **`auth.listSessions()`, `auth.revokeSession(id)`, `auth.revokeAllOtherSessions()`.**
  Three endpoints had been live on the server the whole time and no SDK
  exposed any of them — so "sign out my other devices" existed and was
  unreachable.

  `listSessions` returns where the user is signed in: device label, IP, user
  agent, timestamps, and `isCurrent` marking this device. Token hashes are
  never included; the server excludes them.

  `revokeAllOtherSessions` keeps this session and returns how many ended,
  which is what the feature means after a lost phone.

  Revoking the current session through `revokeSession` ends this one too. The
  local session is not cleared there — the SDK cannot tell from the response
  which session it was, and the next request's 401 handles it. A UI listing
  sessions knows which row is current from `isCurrent` and should call
  `logout()` for that one.

- **`auth.auditLog({limit, offset})`** — the account's own security history,
  for a "recent activity" screen: sign-ins, failures, lockouts, password
  changes, verification. Each event carries what its type is allowed to say
  and nothing more; the server sanitizes them against a per-type field
  allowlist. Returns a page with the total across all pages.

- **`auth.resendVerificationEmailToAddress(email)`** — ask for a new
  verification email with no session. Built for the TypeScript SDKs on
  20 September; this SDK had the same dead end.

  A project requiring verified contact issues no session until the account
  verifies and refuses login until then, so a user whose email went to spam
  or who waited past the link expiry could not sign in to ask for another.
  Returns nothing and reveals nothing: the server answers identically whether
  the address has an account, has none, or is already verified. Show the same
  "check your email" either way, and never say "we sent it".

- The six `x-koolbase-*` identity headers this SDK sends are now pinned by a
  test against the set the API allows, so they cannot drift without failing
  here.

## 12.4.0
- **Fourteen exceptions reported codes the API has never emitted.**
  `EmailAlreadyInUseException` said `email_taken` for a server that says
  `email_in_use`; `UserDisabledException` said `user_disabled` for
  `account_disabled`; the Apple and Google exceptions each reported a
  provider-split code where the server sends one unified code. `code` is a
  public field, and anyone reading it instead of catching by type was
  comparing against a string that would never arrive. Catching by type has
  always worked and is unaffected.

- **`invalid_refresh_token` was unmapped in the database path** — the code the
  server actually sends when a session is over. It fell through to the
  generic fallback, so `koolbaseDataErrorNotifying` never fired for it and
  the session was not cleared. An app could keep a token the server refuses,
  which is the failure that notifier exists to prevent. It now produces
  `KoolbaseSessionExpiredException`, which four doc comments told
  applications to catch and **nothing had ever thrown**.

- **A function that timed out was indistinguishable from one that threw.** A
  504 fell into the generic 5xx branch and arrived as
  `FunctionExecutionException`. Those need different answers — a timeout
  means retry or raise the limit; an exception means fix the code. Now
  `FunctionTimeoutException`, and 429 gets `FunctionRateLimitException`.

- **Forty-four error codes the API emits were not mapped**, arriving as bare
  exceptions so an app's `on` clause silently never ran. Thirteen in auth,
  including `token_expired`, `token_used`, `account_exists`,
  `oauth_only_account` and `insufficient_scope`; the rest across database,
  storage and functions, including `revision_mismatch`'s siblings,
  `plan_limit_reached` (shared across all three families, carrying resource,
  limit and plan), `ambiguous_match` and `upload_expired`.

- **`KoolbaseNotFoundException` and `KoolbaseValidationException` report the
  code they were built from**, not their category. Each stood for several
  codes while reporting one, so a `collection_not_found` response produced an
  exception saying `not_found`.

- Why these were missing:
The API wrote error codes through four different helpers, so no single search
found them all. It now declares every code as a constant in one file, with a
test that fails the build on a literal — which made the comparison against
this SDK exact for the first time. That is how these were found.

Both halves are now guarded here: one test asserts every code maps to its own
exception, another that every exception reports a code the server sends. The
auth error mapping had never had a test before this release.

## 12.3.0
- `auth.changePassword(currentPassword:, newPassword:)`. An app could not
  offer a change-password screen until now; the only route to a new
  password was the reset email. The current password is verified first.
  On success every other session for the user is signed out and this
  device stays in -- a password is usually changed because someone else
  may have it.
- `InvalidPasswordException` when the current password is wrong, or the
  account signed up through a provider and has no password to change;
  the server returns the same code for both so a caller cannot probe an
  account's sign-in methods.
- `WeakPasswordException` is now actually thrown. It was defined and
  mapped to `KoolbaseErrorCode.validation` but nothing raised it: the
  server sent a too-short password back as an uncoded 400 on register,
  and as `invalid_token` on reset. All three password paths now return
  `weak_password`, so the same `catch` covers signup, reset and change.

## 12.2.0
- Pagination. `KoolbaseCollectionList` and `KoolbaseCollectionGrid` show
  a "Load more" past the last loaded record while the collection has
  more -- exact, from the query's total, not a guess from a short page.
  `KoolbaseCollectionController` gains `loadMore()`, `hasMore` and
  `loadingMore`. A list that showed twenty and stopped was quietly
  claiming to be the whole collection.
- `loadMore` does not resubscribe: the realtime subscription stays on
  the first page, so a live insert updates that page in place and the
  pages loaded after it stay put. `refresh()` resets to one page.

## 12.1.0
- `Koolbase.db.aggregate(...)`: `count`, `sum`, `avg`, `min`, `max` over
  the whole authorized set, grouped by a field or a calendar bucket.
  Every result carries its accounting -- how many records contributed
  and how many were skipped as missing or non-numeric -- so a total is
  never a bare number. A calendar bucket requires a timezone; the
  `KoolbaseGroupBy.month(...)` constructors make it impossible to omit.
  Online-only. Read rules apply inside the query.

## 12.0.0
- Flutter Web. `Koolbase.initialize` no longer refuses the browser: auth,
  database, storage, realtime and functions work. Two capabilities are
  absent on web and say so — code push (no binary to patch;
  `Koolbase.codePush` throws, `Koolbase.isCodePushAvailable` is false) and
  offline sync (reads are live, writes go straight out). A web app's
  origin must be added under Configuration → Trusted Origins in the
  dashboard; that list now governs API CORS as well as storage.
- BREAKING: `Koolbase.codePush` throws `UnsupportedError` on web instead of
  `initialize` throwing. Guard with `kIsWeb` or `isCodePushAvailable`.

## 11.6.1
- README documents `KoolbaseCollectionList.visible`; install snippet at ^11.6.1.

## 11.6.0
- `KoolbaseCollectionList.visible`: transform the loaded records before both
  the empty decision and the rows. Runs on every build over what is already
  loaded; it does not query. A filter that leaves nothing shows the empty slot.

## 11.5.0
- Widget tests can now build Koolbase screens. `Koolbase.initializeForTesting()`
  sets up enough SDK for widgets to render — `db` and `auth` exist, every HTTP
  request answers with an empty success, auth storage is in memory — and none
  of the platform channels a widget test cannot answer. `resetForTesting()`
  pairs with it. `InMemoryAuthStorage` is public for your own tests.
- The `httpClient` passed to the database client now reaches every query and
  document reference. It was accepted and never used: queries called the
  package-level `http.post`, so a test client was cosmetic and the database
  could not be exercised without a network.
- An empty bound list inside a scrolling column no longer throws. The empty
  slot pinned its minimum height to the parent's maximum, which in an
  unbounded parent is infinite. Found by a generated widget test.

## 11.4.2
- Device outcomes are now attributable. Every patch event the SDK sent omitted
  `patch_id`, and the server only increments a patch's counters when that field
  is present — so every download and activation ever reported landed in the
  events table and moved no number. The staged patch id is now persisted
  alongside the staged patch number and promoted on activation, so the id
  survives the process boundary between downloading a patch and applying it.
- Android now reports `patch_activated`. The reconcile branch that promotes a
  staged patch on Android logged and returned without sending anything, so the
  platform carrying almost all real traffic had never recorded a single
  activation.
- Failures are no longer silent. A download that returns a non-200, a checksum
  mismatch, an engine that declines to apply a staged patch, and any exception
  thrown in the background check phase each now post `patch_failed` with a
  reason. Previously a device that could not install a patch was
  indistinguishable from one that never tried.
- `app_version` is populated on events rather than sent as an empty string.

## 11.4.1
- Flutter Web now REFUSES at `Koolbase.initialize` rather than starting a
  client whose most important features silently do nothing. Code push, OTA
  updates, offline-first sync and version enforcement have no browser
  equivalent, so this SDK targets Android and iOS; the message points at the
  JS SDK. The package began compiling for web in 11.4.0, which is precisely
  why an explicit refusal became necessary — a working-looking client is
  worse than a clear no.
- `platforms:` is declared in the pubspec (android, ios) rather than inferred,
  so pub.dev states the boundary instead of guessing at it.
- `patch_client` is split by conditional export, and `local_database` passes
  drift's web options. Both are what make the package compile off-device at
  all; neither makes web a supported target.

## 11.4.0
- `Koolbase.storage.publicUrlFor(bucket:, path:, transform:)` — the runtime
  form of `publicUrl` that needs no `projectId` argument. The SDK learns its
  project identity from the bootstrap payload it already fetches and caches;
  apps never carry or compose project identity themselves.
- `KoolbaseStorageProjectIdentityException` (code
  `project_identity_unavailable`) — thrown while identity has not yet
  arrived, i.e. a fresh install that has never completed a bootstrap.
  Deliberately distinct from a `null` public URL, which means the project is
  known and the object simply has no public URL (private bucket). The throw
  also nudges a background bootstrap refresh, so the session heals once
  connectivity returns — no restart needed.
- Bootstrap payload carries `project_id` (server-side from this release) and
  the update gate compares it explicitly: identity is outside the payload
  hash (it can never change), so version comparison alone would have
  discarded the first identity-bearing payload on apps with unchanged
  flags/config.
- The static `publicUrl(projectId:, ...)` is unchanged — still the right
  tool for build-time URL generation where the caller holds the id.

## 11.3.0

- `KoolbaseError` — one canonical, platform-wide error type. Catch anything,
  call `KoolbaseError.from(e)`, branch on `code`. The 44 typed exceptions stay
  exactly as they are; this sits above them, so an app that wants to branch on
  what a failure MEANS no longer has to know the SDK's internal taxonomy.
- Found by measuring rather than guessing. Across 14,732 lines, four places in
  the whole SDK catch a transport failure — so a database read that loses
  connection has been throwing a raw `SocketException` straight through to the
  caller. On a phone with patchy signal that is the most common failure there
  is, and it was the one failure with no typed home. `KoolbaseError.from` maps
  `SocketException`, `TimeoutException` and `ClientException` to
  `KoolbaseErrorCode.network`, which makes it actionable for the first time.
- Normalization is total. Anything at all — an unmapped server code, a bare
  string, an integer — becomes a `KoolbaseError` rather than escaping. This
  runs in error paths, where a second failure has nowhere to go.
- `KoolbaseErrorCode` has eleven members, and the bar for adding one is that
  an application could reasonably do something DIFFERENT because of it.
  `rateLimited` exists because waiting is not retrying. `contactNotVerified`
  exists because it routes to "resend verification", not "check your
  password". Diagnostic distinctions that change nothing an app does stay in
  `message` and `rawCode`, where they belong.
- `retryable` is derived from `code`, not stored, so the two can never
  disagree.
- `details` carries structured context through normalization rather than
  flattening it: the field that collided, the path that was taken, and — for a
  revision mismatch — the server's current record, which is returned WITH the
  refusal precisely so that deciding what to do next needs no second fetch.
- **`message` is developer diagnostic data and must never be shown to an end
  user.** It is English-only, it is not stable API, and it names formats and
  infrastructure: "Phone number must be in E.164 format", "SMS provider not
  configured for this project". Map `code` to your own product copy. That is
  also the localisation boundary — your copy table translates, the SDK does
  not.
- Additive only. Nothing throws differently, no signature moved. Existing
  `catch` clauses keep working unchanged.

## 11.2.1

- Analytics events now carry the signed-in user automatically. `identify()`
  existed, but nothing errored when an app never called it — so every event
  landed anonymous, and retention, funnels and any per-user analysis were
  quietly worthless. Found by looking at a real project: 53 events, 8
  registered users, zero events carrying a user id. The SDK already knows who
  is signed in; it should say so.
- `identify()` still wins where an app has its own identity system, and the
  existing `reset()` releases that override — without it, events keep carrying
  the previous user after they sign out.

## 11.2.0

- `Koolbase.fiscal` — authority-grade sales recording. `submit()` records a
  transaction and drives fiscalization; `status()` follows it and returns the
  certification the tax authority granted (in Ghana: the GRA signature,
  receipt number and verification QR a compliant receipt must carry). Live
  for Ghana's GRA E-VAT; the reference adapter runs the same machine —
  gapless numbering, sealed immutable documents, full evidence — anywhere an
  authority integration doesn't exist yet.
- The `clientRef` you pass is idempotent: resubmitting the same reference
  always returns the same intent, never a second fiscal number. A timed-out
  submit may still have fiscalized, so retrying or polling both converge on
  the truth — the exception message says so rather than leaving you guessing.
- Fiscal deliberately does NOT use the offline write queue. A register needs
  a real answer or an explicit "not yet"; silently queueing a fiscalization
  would let a cashier believe a receipt is legal when the authority has never
  seen it. Offline-capable point of sale should record the commercial sale
  locally and submit fiscally on reconnect — the idempotent `clientRef` makes
  that replay a single call.
- `FiscalIntentResult` exposes `status`, `numbers`, `blockedReason`,
  `certification`, `isFiscalized` and `isPending`. A `blocked` result means
  nothing was consumed — no fiscal number was spent — so fixing the cause and
  resubmitting the same reference resumes that exact transaction. A
  `fiscalized` result with a null certification is valid for document kinds
  the authority acknowledges without certifying (purchase records); it is
  never an error.

## 11.1.1

- Offline writes now refuse with `KoolbaseUnauthenticatedException` when no
  user is signed in, instead of enqueueing under a null owner. A null-owner
  queue row is invisible to every per-user read and replay — the write
  neither fails nor succeeds; it vanishes. Found on device as a parked
  ticket that never reached the server. Signed-in offline behavior is
  unchanged. Mirrors the React Native SDK's fix of the same bug.

## 11.1.0

- `KoolbaseQuery.get()` gains `fresh: true` — skips the cache and returns
  the network's answer directly. Required for read-after-write (verifying
  the effect of a write you just made), reconciliation, and local
  projections that must only ingest server-provenance data. A fresh read
  still updates the cache, so SWR callers benefit from it. Plain `get()`
  behavior is unchanged.

## 11.0.0

## BREAKING — `signUp` returns `SignUpResult`, not `KoolbaseUser`

A project can now require a verified contact channel before any session is
issued (Koolbase dashboard → auth settings). When that is on, signup creates
the account but returns NO session — the user must verify first. The old
return type could not express that, and a null session reached
`AuthSession.fromJson` and threw.

Branch on `verificationRequired`; `user` is present either way:

    final result = await Koolbase.auth.signUp(email: e, password: p);
    if (result.verificationRequired) {
      showVerifyScreen(result.user.email);   // account exists, NOT signed in
    } else {
      goHome(result.user);                    // signed in, session stored
    }

Migration from 10.x — `signUp` previously returned the user directly:

    // before
    final user = await Koolbase.auth.signUp(email: e, password: p);
    goHome(user);

    // after
    final result = await Koolbase.auth.signUp(email: e, password: p);
    goHome(result.user);

If your project does not require verified contact — the default for every
project that existed before this release — `verificationRequired` is always
false and `result.user` behaves exactly as the old return value.

## Added — `ContactNotVerifiedException`

Thrown by `login` when the project requires a verified contact channel and the
account has none. The credentials were CORRECT; the policy refused. Distinct
from `InvalidCredentialsException` so apps can route to resend-verification
rather than telling the user to re-check a password that was right.

A verified email, a verified phone, or a federated provider identity all
satisfy the requirement — OAuth and phone sign-in are unaffected.

## 10.5.0

## Added — KoolbaseCollectionGrid

The same collection, laid out as a grid rather than a list. Shares
KoolbaseCollectionController with KoolbaseCollectionList, so
stale-while-revalidate, pull-to-refresh and the loading/empty/error slots
behave identically — the two widgets differ only in layout.

    KoolbaseCollectionGrid(
      collection: 'products',
      crossAxisCount: 2,
      itemBuilder: (context, record) => ProductTile(record),
    )

Fixed cross-axis count rather than responsive reflow: a caller who needs
reflow can vary crossAxisCount from a LayoutBuilder, and building that in
would have meant guessing at tile sizing for everyone else.

## 10.4.0

## Fixed — streams now behave the way they read

Two gaps that both surfaced as "the UI just doesn't update". Nothing
errored, nothing logged, the data was simply absent — the worst kind of
bug to hand a developer, and both were found by building an app against
the SDK rather than by reading it.

- **`.stream` now fetches on first listen.** It was a bare relay off a
  broadcast controller: `get()` performed the fetch and pushed refreshes
  into it, so a stream-only listener waited forever on a collection
  nothing else had read. A stream that stays silent until an unrelated
  call happens to populate the cache is indistinguishable from a broken
  one, and the caller has no way to tell the difference. The initial
  fetch is cache-first, exactly as `get()` is.

- **Writes now refresh open streams.** `insert`, `upsert`, `deleteWhere`,
  `batch`, and conflict resolution all invalidated the collection cache
  and stopped — which only affects the NEXT query. A listener already
  watching sat unchanged until something happened to re-fetch, so a
  message sent into a chat thread did not appear in that thread.

  Each open query re-runs ITSELF and pushes its own result, so a stream
  only ever receives records matching its own filters. The refresh is a
  registered closure per stream rather than something rebuilt from the
  stream key: a key carries collection, filters, and user — not ordering,
  limit, or populated fields — so a reconstructed query would run
  differently and push the wrong records into a stream that never asked
  for them. Mutation-verified: dropping the collection filter refreshes
  every query in the process.

Neither is breaking. Code that called `get()` before listening still
works; it simply no longer has to.

## 10.3.0

## Added — behavioral widgets: the SDK now ships correctness, not just calls

- `KoolbaseAuthGate`: branches the tree on auth state correctly. Calls
  `restoreSession()` once at mount behind a `restoring` slot, so a returning
  user never sees a login-screen flash; seeds synchronously from
  `currentUser` (the auth stream is a broadcast with no replay — a
  listen-only gate would hang forever); maps `RestoreResult.offline` to
  signed-IN per its optimistic semantics, exposing `restoredOffline`; a
  restore that throws lands on signed-out, never a crash. Headless with
  slots: `signedIn` and `signedOut` required, `restoring` optional.
- `KoolbaseAuthScope` (InheritedWidget): descendants read
  `user`/`status`/`restoredOffline` without statics, rebuilding on identity
  change.
- `KoolbaseCollectionList`: an opinionated list over a collection —
  `ListView.separated` inside a `RefreshIndicator` — with the
  stale-while-revalidate contract handled: the cached first arrival renders
  (`isFromCache` exposed), the background network arrival replaces it, a
  failed refresh keeps the records (stale beats blank; only a first load
  with nothing to show is an error state, with a retry slot). Per-item
  appearance is the caller's `itemBuilder`; `empty`/`error`/`loading` are
  slotted, and the empty state stays pull-refreshable.
- `KoolbaseCollectionController`: the list's data half, widget-free —
  fetch, stream subscription, and refresh lifecycle for custom scroll
  layouts (grids, slivers) without re-implementing the SWR discipline.

## Fixed — query streams are per-query, matching their documented contract

- Query refresh streams were keyed by collection name alone, so two
  DIFFERENT queries on one collection shared a controller: each background
  refresh emitted its records to both listeners — silently wrong data on
  any screen with two lists over the same collection. Streams are now keyed
  by query identity (collection + filters + user), the same construction as
  the cache key. `KoolbaseQuery.streamKey` exposes the identity for
  consumers managing subscriptions across rebuilt query instances.
- Behavior note: a stream on a never-fetched query no longer receives
  refreshes triggered by OTHER queries on the same collection — that was
  the contamination, not a feature. The common pattern (build a query,
  `get()`, listen to the same query's `stream`) is unchanged.
- Reminder: `KoolbaseQuery`'s builder methods mutate their instance —
  construct a fresh query per fetch. `KoolbaseCollectionList`'s `query`
  callback does this for you and must be deterministic.

## 10.2.0

## Added — insert-conflicts are real, and resolvable

- `ConflictOperation.insert`: a queued insert refused as a duplicate (unique
  constraint) is held like any other terminal refusal — previously its
  operation was coerced to `update`, and resolving it issued a PATCH against a
  record id that exists nowhere.
- Resolving a rejected insert IS the insert, retried. `resolveWithMerge`
  carries amended data (the "fix the colliding title" path). Unconditional —
  no record, no revision to be conditional against. The conflict's id rides as
  the idempotency key, so a resolution whose response is lost returns the
  original on retry rather than duplicating.
- `resolveWithServer` on an insert-conflict means the colliding row stands:
  the conflict clears without a request.

## 10.1.2

## Fixed — a refused resolution now teaches the stored conflict

- Resolving a conflict is conditional on the server revision the refusal
  reported. When the record moved AGAIN while someone was deciding, the
  resolution was correctly refused — but the stored conflict never absorbed the
  409's current revision, so every retry replayed the stale condition and a
  conflict whose resolution failed once was permanently unresolvable except by
  abandon. Device-proven on the React Native side; identical defect here.
- The refusal now updates the stored conflict (revision and fresh server
  snapshot — divergence recomputes automatically) and rethrows
  `KoolbaseRevisionMismatchException` with "review and retry": the next attempt
  is conditional against reality, and succeeds if the user re-decides.
- Internal: the conflict-resolution HTTP path is now injectable
  (`httpClient` constructor parameter) — an unmockable resolution path is why
  this bug had no test to catch it.

## 10.1.1

## Changed — signed out is a refusal, not an empty list

- `pendingWrites()` and `watchPendingWrites()` now throw
  `KoolbaseUnauthenticatedException` when no user is signed in (the stream
  emits it as an error event, per emission — a sign-out under a live badge
  becomes an error, not a fake zero). Previously the null identity filtered to
  a silent empty — indistinguishable from "all synced" — and could even match
  legacy null-owner writes. Found on device: a signed-out display showed 0
  pending while a user's queued writes sat unsent.
- Check pending writes BEFORE signing out (as the README example always
  showed); after sign-out the question has no answer and now says so.

## 10.1.0

## Added — the queue is observable

- **`Koolbase.db.pendingWrites()`** — changes made offline, waiting to be sent,
  oldest first. For sync indicators and for warning a user about to log out
  with unsynced edits: queues are per-user and survive logout by design, so
  those edits sync whenever that user next signs in on this device — possibly
  never. `conflicts()` got this treatment; the queue, the same durable state
  one step earlier, now has it too.
- **`Koolbase.db.watchPendingWrites()`** — the live version, for a sync badge,
  mirroring `watchConflicts()`.
- Both are per-user, reading identity through the sync engine — the same object
  replay consults, so the filter and the replay skip can never disagree.
- The returned `PendingWrite` deliberately excludes replay internals (baselines,
  revisions, raw payloads). A delete carries no `data`: there is nothing the
  user "changed", only a removal.

## 10.0.0

## Breaking — one exception hierarchy

The three exception families were unrelated roots, each implementing `Exception`
directly. They now share one:

```text
KoolbaseException
├── KoolbaseAuthException
├── KoolbaseDataException
├── KoolbaseStorageException
└── KoolbaseUnauthenticatedException
```

**A rejected credential is no longer a data error.** It was
`KoolbaseSessionExpiredException extends KoolbaseDataException`, so code
catching `KoolbaseDataException` around a query caught it too. It is now
`KoolbaseUnauthenticatedException`, a sibling. Catch it explicitly:

```dart
try {
  await Koolbase.db.collection('posts').get();
} on KoolbaseUnauthenticatedException {
  await goToLogin();
} on KoolbaseDataException catch (e) {
  showError(e.message);
}
```

`KoolbaseSessionExpiredException` remains as a deprecated subclass, so existing
catches still match. It will be removed in 11.0.0.

**Renamed because the old name over claimed.** A 401 covers an expired session, a
revoked key, and malformed or missing credentials, and the server does not
distinguish them. Signing a user out on a revoked API key would be acting on a
precision that never existed.

## Added — Function failures are told apart

Every failed invocation raised one type carrying a status number, so a missing
Function, a caller without permission, a Function that threw, and an exhausted
plan limit all arrived identically. An application had to read the number to
tell them apart — and they call for entirely different responses.

- `FunctionNotFoundException` — nothing deployed under that name
- `FunctionPermissionException` — the caller may not invoke it
- `FunctionValidationException` — the Function rejected its arguments
- `FunctionExecutionException` — the Function ran and threw
- `FunctionQuotaExceededException` — the plan's invocations are used up

`FunctionInvokeException` remains the base, so existing catches still match, and
it now sits under `KoolbaseException` with the other families.

A 401 raises `KoolbaseUnauthenticatedException` rather than a Function type: a
rejected credential is not a Function failure. A 403 deliberately does not —
signing a user out for calling something they are not allowed to call would be
wrong.

## Fixed — every surface clears the session

Only database calls cleared a rejected session. Storage, Functions, and
background sync did not, so an app whose failing call happened to be an upload
or a Function invoke kept believing it was signed in — the loop 9.7.0 fixed, on
three other surfaces.

All four now clear it and raise `KoolbaseUnauthenticatedException`, so one
handler covers the SDK rather than one per subsystem.

## 9.9.0

## Added — conditional writes

`update` and `delete` take an optional `expectedRevision`, applying the write
only if the record still carries it and throwing
`KoolbaseRevisionMismatchException` — with the record as it now stands —
otherwise.

```dart
final record = await Koolbase.db.doc(id).get();
await Koolbase.db.doc(id).update(
  {'title': 'Corrected'},
  expectedRevision: record.revision,
);
```

Opt-in: a write without it behaves exactly as before. The check and the write
are one operation on the server, so nothing can land between them — which
reading a record, comparing it, then writing cannot promise.

Worth reaching for where two things can write the same record. Without it, the
second write replaces the first and neither writer learns that it happened.


## 9.8.0

## Added — offline update and delete

Insert, update, and delete now all queue when the network is unreachable.
Previously only inserts did: an update or delete threw, so a user without
connectivity could create data but not correct or remove it.

```dart
await Koolbase.db.doc(id).update({'kg': 68.6});  // queued, applied on reconnect
await Koolbase.db.doc(id).delete();              // same
```

**An offline update or delete requires having read the record.** Replaying a
change without knowing what it was composed against means applying it blindly,
overwriting whatever happened in the meantime with nobody able to tell. The SDK
has that state if the record was read on this device — through a query, a
`doc().get()`, or because it was created here. If not, the write throws
`KoolbaseOfflineBaselineUnavailableException` rather than queueing. Deliberate:
most offline updates being conflict-safe and some quietly not is a worse
guarantee than a clear refusal.

**Conflicts.** A queued write replays only if the record still carries the
revision it was based on. If something changed it meanwhile, the write is refused
and becomes a conflict — held, not applied, not lost, and surviving restarts.

```dart
final conflicts = await Koolbase.db.conflicts();
Koolbase.db.watchConflicts().listen(...);

await conflict.resolveWithLocal();
await conflict.resolveWithServer();
await conflict.resolveWithMerge({...});
await conflict.abandon();
```

Conflicts do not expire. An app that never reads them accumulates them
invisibly, with the changes they hold never applied. If you support offline
editing, surface them somewhere.

## Changed

- Records now carry `revision`, which the server advances on every write.
- Query results cache each record individually, so anything the user has seen can
  be edited offline. Previously a query cached only its result set.
- Direct online writes are unchanged and remain unconditional. The concurrency
  guarantee added here applies to queued replay.

## Note for existing code

An offline `update` or `delete` that previously threw now succeeds and returns
optimistically. Code written to treat that failure as an error will find it no
longer occurs — which is the point, but it is a change to paths you may already
have written around.

## Local database

Schema 3 → 5. Queued writes gain the state they were composed against; cached
records gain their revision; conflicts get their own table.

Records cached before this version have no revision and cannot be edited offline
until they are read again. Nothing is lost, and skipped writes are logged.

## 9.7.0

## Changed — read this before upgrading

- **A rejected session now signs the user out.** When the server refuses a
  session token (401), the SDK clears the stored session and throws
  `KoolbaseSessionExpiredException`. Previously a 401 produced a generic
  `KoolbaseDataException` and the session stayed on disk, so an app kept
  believing it was authenticated and looped: call, reject, retry, forever, with
  no path back to login.

  If your app catches exceptions broadly around data calls, note that by the
  time you catch this one the user is already signed out. Route to login rather
  than retrying.

  Verified on device: a session invalidated server-side (password reset) left a
  stale token on the device; the next call returned 401, the SDK cleared the
  session, and the app routed to login with no app-side handling.

  This only fires when the server actually rejects the call. A Function deployed
  without `requires_auth` runs with an unauthenticated context and returns
  whatever error it decides — a 200 carrying a failure, which no SDK can
  classify. Deploy Functions that assume a signed-in caller with
  `--requires-auth` so the platform rejects the invoke before your code runs.

  A 403 is unchanged and still means a permission failure — the session is
  valid, the caller may not touch that resource. Only 401 clears.

## Added

- **`auth.clearStoredSession()`** — discards the persisted session without
  contacting the server. For when the session is already known to be unusable:
  the token was refused, or a build was pointed at a different project and the
  stored session belongs to the old one. Unlike `logout()` there is no server
  call, and it is safe in any state including with no session at all.

## Fixed

- **Queued offline writes are no longer replayed under the wrong user.** The
  write queue is per-device and outlives sessions, so a write made offline could
  be sent after someone else had signed in on the same device — attributing one
  user's record to another. Writes now record who made them and are only
  replayed under a session for that same user.

  Local database schema 2 → 3. Existing queued writes are preserved but have no
  recorded owner, so they are not replayed; they are logged when skipped.

- The SDK now tracks the signed-in user itself for offline attribution rather
  than depending on the app calling `setUserId`.

## 9.6.0

## Added

- **`auth.resendVerificationEmail()`** — re-send the email-verification link
  to the current authenticated-but-unverified user. Returns
  `ResendVerificationResult` with `expiresAt` and `cooldownUntil` (for a
  "resend in N seconds" countdown), or `alreadyVerified: true` when the
  account is already verified (nothing is sent). Server-throttled: a 60s
  cooldown between resends and a daily cap. Throws `ResendCooldownException`
  (recoverable — retry after cooldown) or `ResendDailyCapException`. The
  automatic verification email sent at sign-up does not count against the
  cooldown, so the first manual resend is always allowed.

## 9.5.0

**Breaking: `Koolbase.messaging.send()` removed.** Sending push notifications is server-initiated only — it requires a secret `kb_live_` key and must run on
your backend or in a Koolbase Function, never in the app. The publishable key the SDK holds ships inside your app binary; allowing it to send would let
anyone who extracts it push to your users. The API already rejects publishable-key sends with 401. Device registration
(`Koolbase.messaging.registerToken`) is unchanged. See docs: /sdk/messaging.

**Fixed: in-app `functions.deploy()` now uses the auto-refreshing session token.** It previously read a manually-set static token that expired after 15
minutes while `invoke()` (which already auto-refreshed) kept working — so a long-lived app could see deploys fail while invocations succeeded. `deploy()`
now shares `invoke()`'s token path. The removed `setAuthToken()` method is no longer needed; the SDK manages the session token itself.

## 9.4.1

**Fix: package failed to compile on stock Flutter (all platforms).** 9.4.0 unconditionally imported `dart:_internal` (VM code-push bindings that
resolve only against the Koolbase-patched engine). The stock Dart frontend rejects platform-private imports at kernel compile, so every build failed with
"Can't access platform private library" — analyzer-clean, caught only at build time. The bindings are now a stock-safe stub: on a stock engine, code push
reports "engine not present" through existing failure paths (`koolbaseBuildId()` returns `''`, `applyKoolbasePatch` returns sentinel `-990`). No API changes; upgrading from 9.4.0 requires no code changes.

## 9.4.0

- **Code Push (VM-level, iOS): flash-free boot apply.** `Koolbase.initialize` now completes the iOS boot-time patch apply (local disk only, ~5ms measured on device) before returning, so the app's first frame already runs the patched code — the brief v1→v2 flash on cold launch is gone, with zero configuration. The network check/download remains fully asynchronous and can never block startup.
- **Code Push (VM-level): device outcome events.** The client reports `patch_downloaded` (on successful stage), `patch_activated` (on the boot that promotes a new patch, with `patch_number`), and `patch_failed` (on rejection, with the rejection code and whether the artifact was newly staged or the durable copy) to `/v1/code-push/patch-events`. Dashboards and rollout decisions can now count real device activations instead of inferring installs from patch-check serves. Fire-and-forget: event reporting never delays boot and failures are silent.
- **Code Push (VM-level, iOS): correct patch bookkeeping after rejections.** The boot apply now records what actually happened (new patch applied / durable re-applied / clean base boot) and reconciliation consumes that record. Previously, a rejected download that fell back to the existing patch could mark the rejected patch as current — the device then reported a patch it wasn't running, suppressing future update offers. A clean base boot (e.g. after an app-store update invalidates a persisted patch) now also resets the reported patch to 0.
- **Code Push (VM-level, iOS): rejected patches are quarantined, not retried.** A persisted patch that fails verification (for example, stale after an app update) is moved aside on first rejection instead of being re-read and re-rejected on every subsequent launch. Quarantined artifacts are removed once a healthy boot completes.

## 9.3.0

- **Code Push (VM-level):** the client now reports `flutter_version` on patch-check so the resolver can refuse a patch built on a different Flutter engine version.
  - Reads the CLI-stamped `assets/koolbase_flutter_version` asset (written by `koolbase build` / `koolbase release`) and sends it alongside `build_id` / `release_version`.
  - Pairs with the server-side resolver guard that constrains matching on `flutter_version`, closing two cross-engine mis-serve cases (colliding `build_id` across engine versions; `release_version` matching on app version alone).
  - Fully backward-compatible: an app built without the asset sends no `flutter_version` and the server falls back to legacy matching — no change for apps already in the field.

## 9.2.1

- Widen `package_info_plus` to `>=8.0.0 <10.0.0` and `flutter_secure_storage` to `>=9.0.0 <11.0.0`. The SDK only uses the stable surface of both (PackageInfo version/buildNumber; SecureStorage read/write/delete with default AndroidOptions and standard KeychainAccessibility), so the previous latest-major pins needlessly blocked — and for secure_storage risked force-migrating — host apps on the prior major.

## 9.2.0

- **Code Push (bundle):** recall/rollback now actually reverts a recalled bundle on device.
  - The runtime resolver persists a pending-revert marker when the server issues a rollback and consumes it at the start of the next cold launch, before re-applying any stored bundle. Previously the rollback was logged but never persisted, so a recalled bundle kept re-applying on every launch.
  - Pairs with the server-side resolver fix returning rollback/revert_to:0 when a device runs a bundle that has been recalled with no published replacement.
  - Affects iOS and Android bundle recall.

## 9.1.0

- **Code Push (VM-level):** `KoolbaseVmPatchClient` — over-the-air Dart code updates for Android.
  - Self-contained: no MainActivity or platform-channel wiring required.
  - Checks in with the Koolbase resolver, downloads and stages patches; the Koolbase engine applies them on next launch with signature + build_id verification and automatic crash-revert.
  - Per-ABI build_id resolution for multi-ABI app bundles (arm64-v8a / armeabi-v7a).
  - Reports the running build's build_id and current patch number on check-in.

## Changelog

## 9.0.0

### Breaking changes

- None. `mode` and `minSimilarity` are both optional; existing
  `searchSemantic` callers continue to work unchanged. Major bump reflects
  the conceptual expansion of the search contract (three retrieval modes
  instead of one), not API-breaking removals.

## Added

- `KoolbaseQuery.searchSemantic` accepts a new `mode` parameter of type
  `KoolbaseSearchMode`. Three retrieval strategies are supported:
  - `KoolbaseSearchMode.semantic` (default) — pure vector search via HNSW
    on cosine distance. Best for fuzzy / conceptual queries.
  - `KoolbaseSearchMode.lexical` — pure BM25 over the field's source text
    via Postgres `ts_rank_cd`. Best for exact terms, codes, names.
  - `KoolbaseSearchMode.hybrid` — vector + lexical fused with reciprocal
    rank fusion (k=60). Generally the strongest default for production
    search.
- `KoolbaseQuery.searchSemantic` accepts a new `minSimilarity` parameter
  (0..100, optional). Server-side filter that drops results below the
  given similarity percentage before they cross the wire. Saves bandwidth
  on weak matches. Only valid for semantic and hybrid modes; the server
  rejects it on lexical mode (BM25 ranks aren't comparable to cosine
  similarity).
- New `KoolbaseSearchMode` enum exported from
  `package:koolbase_flutter/koolbase_flutter.dart`.

### Server requirements

- Requires Koolbase API release with hybrid search shipped (June 8 2026
  or later).
- Lexical and hybrid modes require the vector field to have a
  `source_field` configured. The lexical sidecar table populates
  automatically on record write via the same hook that drives auto-embed.

## 8.0.0

## Breaking changes

- `KoolbaseQuery.searchSemantic`: the `queryVector` parameter is now optional.
  Existing callers continue to work unchanged — the breaking aspect is that
  the SDK now validates that exactly one of `queryVector` / `queryText` is
  supplied, and throws `ArgumentError` otherwise.

## Added

- `KoolbaseQuery.searchSemantic` accepts a new `queryText` parameter. When
  supplied, the server embeds it inline using the vector field's configured
  provider (Gemini or OpenAI) before running HNSW lookup. No client-side
  embedding model required for typical search use cases.
- `KoolbaseQuery.embedText` queues an embedding job for a specific record's
  vector field. Used for backfilling vectors on records that pre-date the
  auto-embed hook, or for embedding text other than the record's
  configured source field.

## Server requirements

- Requires Koolbase API release `771728d` or later (Phase 2 Stage A3a).
- Auto-embed on record write is automatic once a vector field has its
  `embedding_provider`, `embedding_model`, and `source_field` configured
  (see [docs](https://docs.koolbase.com/database/vectors)).

## 7.0.0

## Added

- **Semantic search via vector similarity** — query records by meaning, not just by field equality. New methods on the database namespace mirror the server-side vector primitive shipped in Koolbase Phase 1 AI:
  - `Koolbase.db.doc(id).setVector(field, vector)` — store a vector for a record
  - `Koolbase.db.doc(id).getVector(field)` — read a stored vector
  - `Koolbase.db.doc(id).deleteVector(field)` — remove a vector
  - `Koolbase.db.collection(name).searchSemantic(field:, queryVector:, limit:, where:)` — HNSW similarity search with optional filter scoping, returning ranked hits with cosine distance
- New types: `KoolbaseVector`, `KoolbaseSemanticHit`, `KoolbaseSemanticSearchResult`
- New typed exception: `KoolbaseVectorDimensionMismatchException` for length-mismatch errors

### Notes

- Vector fields must be declared on a collection ahead of time via the Koolbase dashboard or CLI; the mobile SDK does not declare schema.
- Supported dimensions in this release: 384, 768, 1024, 1536. Higher dimensions (e.g. OpenAI text-embedding-3-large at 3072) will be supported in a future release once pgvector is upgraded — in the meantime, use the model's `dimensions=1536` parameter (Matryoshka truncation).
- Vector operations are online-only — they're not cached locally or queued offline because HNSW search has no useful offline semantics.
- Semantic search respects the collection's read rule the same way `.get()` does: owner/scoped/conditional rules are applied after the HNSW lookup, so strict rules may return fewer than `limit` results in this version.

### Migration

Purely additive — no existing methods or types changed. Upgrading from 6.x requires only `flutter pub upgrade koolbase_flutter` and a re-run of `flutter pub get`.

## 6.5.0

Object versioning support — full read + write surface against versioned
buckets. None of this changes existing behavior on non-versioned buckets.

### New

- `KoolbaseObjectVersion` model — one entry in a path's version timeline.
  Carries `versionId`, `size`, `metadata`, `isDeleteMarker`, `isCurrent`,
  `createdAt` and the rest of the version-row shape.
- `KoolbaseStorageClient.listVersions({bucket, path})` — returns the full
  timeline newest-first, current + history mixed.
- `KoolbaseStorageClient.getVersion({bucket, path, versionId})` — metadata
  for one specific version.
- `KoolbaseStorageClient.restoreVersion({bucket, path, versionId})` — brings
  a history version back to current; the previously-current row is
  snapshotted to history first, so the restore is itself a versioned event.
- `KoolbaseStorageClient.purgeVersion({bucket, path, versionId})` — hard
  removes a single history version (row + R2 bytes).

### Extended

- `KoolbaseStorageClient.getDownloadUrl(...)` accepts an optional
  `versionId` — when present, the returned URL points to that specific
  version's bytes from `.versions/`.
- `KoolbaseStorageClient.delete(...)` accepts an optional `forcePurge`
  — `true` wipes the entire timeline for the path (all history rows,
  all `.versions/` R2 keys, canonical, and the current row).

## 6.4.0

* feat(storage): edge image transforms (Gap #8).
  - New `KoolbaseImageTransform` value class — width, height,
    format, quality, fit, dpr, gravity. Pair with the new
    `KoolbaseImageFormat`, `KoolbaseImageFit`, and
    `KoolbaseImageGravity` enums for type-safe option construction.
    Out-of-range numeric values clamp silently to Cloudflare's
    valid ranges (width/height 1–2000, quality 1–100, dpr 1–3).
  - `KoolbaseStorageClient.publicUrl({transform})` and
    `KoolbaseObject.publicUrl(bucket, {transform})` accept an
    optional transform; the resulting URL hits Cloudflare's image
    pipeline at `cdn.koolbase.com/cdn-cgi/image/<opts>/...` and
    serves a resized, re-encoded copy of the source. Original URL
    behavior unchanged when `transform` is omitted.
  - `KoolbaseStorageClient.publicUrlWithPreset({projectId,
    presetName, bucket, path})` and
    `KoolbaseObject.publicUrlWithPreset(bucket, presetName)`
    resolve a named preset stored server-side (managed via the
    dashboard or REST API) at `cdn.koolbase.com/p/{project_id}/
    {preset_name}/{bucket}/{path}`. Edit the preset once on the
    server and every URL using it updates as the edge cache rolls
    over.
* Cloudflare bills unique transformations per calendar month;
  every Koolbase account includes 5,000 free. Transformed
  responses are edge-cached for 4 hours.
* No breaking changes. All new APIs are additive; existing
  `publicUrl` calls without `transform` produce the exact same
  URL they did in 6.3.0.

## 6.3.0

* feat(storage): public bucket CDN URLs (Gap #2 SDK polish).
  - `KoolbaseObject` gains an `r2Bucket: String` field identifying
    which physical R2 bucket holds the object's bytes. Always
    populated. `'koolbase-storage-public'` means the object has a
    stable CDN URL; anything else (typically `'koolbase-storage'`)
    means it's in private storage and reads go through a presigned
    URL via `getDownloadUrl`.
  - `KoolbaseObject.publicUrl(String bucketName)` returns the stable
    `https://cdn.koolbase.com/...` URL for the object when it lives
    in the public R2 bucket, `null` otherwise. Use this when you
    have an object instance and want a safe URL — returns `null`
    rather than a URL that 404s for private or legacy public-bucket
    files.
  - `KoolbaseStorageClient.publicUrl({projectId, bucket, path})` —
    static helper that builds the CDN URL pattern unconditionally.
    Use for build-time URL generation where you have the inputs but
    don't need (or want) a check that the file is actually in a
    public bucket.
* No breaking changes. `getDownloadUrl` already returns the CDN URL
  for objects in public buckets since the server-side Gap #2 deploy
  on Jun 2 2026 — this release just makes that URL constructible
  without a network round-trip.

## 6.2.0

* feat(storage): custom object metadata. Attach arbitrary key/value
  pairs to stored objects at upload time, mutate via merge semantics
  post-upload, read alongside any `KoolbaseObject`.
  - `KoolbaseStorageClient.upload()` gains an optional
    `metadata: Map<String, String>` named param. Set at confirm time;
    REPLACES prior metadata on the `overwrite: true` path (matches
    GCS semantics — a new upload at a path produces a new object,
    not a patch of the old).
  - New `KoolbaseStorageClient.updateMetadata()` method with merge
    semantics: keys with a non-null value are set/updated, keys with
    `null` are deleted, keys absent from the payload are untouched.
    One call handles add, update, and delete atomically.
  - `KoolbaseObject` gains a `metadata: Map<String, String>` field.
    Always non-null — `{}` when empty, never `null` — so callers can
    treat it as a guaranteed map without nil checks.
  - New `KoolbaseStorageMetadataInvalidException` (extends
    `KoolbaseStorageException`) thrown for server-side validation
    failures. Its `detail` field names the failing key and rule
    (e.g. `key "bad key": must match [a-z0-9_]+`,
    `exceeds 50 keys (got 53)`) so callers can surface actionable
    errors without guessing what shape rule was violated.
* Validation rules (server-side, recreated for SDK doc convenience):
  ≤50 keys, ≤8KB total, keys 1–64 chars `[a-z0-9_]+`, values ≤1024
  chars, leading underscore reserved for system keys.

## 6.1.1

### Fixed

- Storage error mapper switches on lowercase wire codes (`path_conflict`,
  `quota_exceeded`, `file_too_large`, `mime_not_allowed`) after the server
  normalized storage codes to lowercase snake_case. Without this patch,
  v6.1.0 customers see generic `KoolbaseStorageException` instead of the
  typed subclass for storage limit errors. No semantic changes beyond
  the case match.

## 6.1.0

* feat(storage): three new typed exceptions for bucket-limit failures
  introduced server-side in Storage #2. All extend
  `KoolbaseStorageException` so existing catch-all blocks continue to
  work; catch the specifics to branch on the kind of limit hit.
  - `KoolbaseStorageQuotaExceededException` — 409 + `QUOTA_EXCEEDED`,
    thrown when an upload would push the bucket past its
    `max_size_bytes` cap.
  - `KoolbaseStorageFileTooLargeException` — 413 + `FILE_TOO_LARGE`,
    thrown when a single file exceeds the bucket's
    `max_file_size_bytes` cap.
  - `KoolbaseStorageMimeTypeException` — 415 + `MIME_NOT_ALLOWED`,
    thrown when an upload's content-type isn't in the bucket's
    `allowed_mime_types` allowlist (supports `type/*` wildcards).
* Mapper (`koolbaseStorageError` / `koolbaseStorageErrorFromResponse`)
  recognizes the new codes and the new HTTP statuses (413, 415).
* Backwards-compatible: existing callers using
  `on KoolbaseStorageException` keep working; the new types let callers
  surface clearer messages or prompt the user to delete files / pick a
  smaller file / pick a different file type.

## 6.0.0

### Breaking — realtime

- `Koolbase.realtime.on` / `onRecordCreated` / `onRecordUpdated` / `onRecordDeleted` no longer take a `projectId` — the project is derived from your session token, matching the React Native SDK. Migrate `on(projectId: ..., collection: 'x')` to `on(collection: 'x')`.

### Breaking — storage

- `KoolbaseStorageClient.upload()` is now **safe-by-default**. Uploads to a
  path where an object already exists are **rejected** with a new
  `KoolbaseStorageConflictException` instead of silently overwriting the
  existing object. Pass `overwrite: true` to opt into the previous
  replacing behavior.
- Storage operations now throw typed `KoolbaseStorageException` subtypes
  instead of generic `Exception` — catching `Exception` still works but
  catching the specific subtypes (or the `KoolbaseStorageException` base)
  gives you cleaner branching.

### Added

- `KoolbaseStorageException` — base class for all storage failures, mirroring
  the `KoolbaseDataException` pattern from the database layer.
- `KoolbaseStorageConflictException` (`code: PATH_CONFLICT`) — thrown when an
  upload would replace an existing object and `overwrite: false`. Exposes the
  colliding `path` from the server response.
- `KoolbaseStorageNotFoundException`, `KoolbaseStorageValidationException`,
  `KoolbaseStoragePermissionException` — typed exceptions for the other
  storage error classes (404, 400, 403). Storage operations now throw these
  instead of a generic `Exception`.
- `koolbaseStorageError(statusCode, body)` and
  `koolbaseStorageErrorFromResponse(res)` — code-first response-to-exception
  mappers, matching the database layer's pattern.

### Migration — storage uploads

**If your app uploads to deterministic paths** (e.g. `avatars/{user_id}.png`)
**and relied on the upload silently replacing the previous file:**

```dart
// Before — silent overwrite
await Koolbase.storage.upload(
  bucket: 'avatars',
  path: 'me.png',
  file: file,
);

// After — explicit overwrite
await Koolbase.storage.upload(
  bucket: 'avatars',
  path: 'me.png',
  file: file,
  overwrite: true,
);
```

**If you want a conflict prompt** (recommended for user-supplied filenames):

```dart
try {
  await Koolbase.storage.upload(
    bucket: 'documents',
    path: filename,
    file: file,
  );
} on KoolbaseStorageConflictException catch (e) {
  final ok = await showConfirm('${e.path} already exists. Overwrite?');
  if (ok) {
    await Koolbase.storage.upload(
      bucket: 'documents',
      path: filename,
      file: file,
      overwrite: true,
    );
  }
}
```

**If you catch generic exceptions from storage operations**, consider
catching `KoolbaseStorageException` (or specific subtypes) for cleaner
error handling:

```dart
try {
  await Koolbase.storage.upload(...);
} on KoolbaseStorageConflictException {
  // Path already exists — prompt user
} on KoolbaseStorageNotFoundException {
  // Bucket missing or deleted
} on KoolbaseStoragePermissionException {
  // Caller not authorized
} on KoolbaseStorageException catch (e) {
  // Any other storage error
  showError(e.message);
}
```

### Server requirements

- Requires a Koolbase server build with `PATH_CONFLICT` 409 support
  (shipped alongside this release).

## 5.1.0
### Fixed

- Realtime now connects. The client was protocol-correct but was never handed an access token (the push-based `setToken` was never wired), so it never connected. Switched to the same token-provider model as the other clients; it now authenticates with the user session and streams `created`/`updated`/`deleted` events.

### Removed

- `KoolbaseRealtimeClient.setToken` — dead push-model plumbing that was never wired. The token now flows from the SDK automatically.

## 5.0.0
### BREAKING — security

- Data-plane requests (database, storage, functions, offline sync)
  authenticate with the signed-in user's access token (Authorization: Bearer)
  instead of the x-user-id header. The header is no longer sent or trusted.
  Requires the matching Koolbase server build.
- KoolbaseStorageClient.upload() no longer accepts a `userId` parameter —
  identity comes from the active session automatically.
- End-user identity now flows automatically from Koolbase.auth; manual
  Koolbase.db.setUserId(...) is no longer needed for auth (it remains only for
  tagging offline-cached records).

### Added

- KoolbaseAuthClient.validAccessToken() — returns a currently-valid token,
  refreshing (single-flight) near expiry; data-plane clients pull from it per
  request so identity follows the live session.

## 4.1.0

- **Code Push — mandatory bundles.** The SDK now honors a bundle's `mandatory` flag (set from the dashboard or via `PATCH /mandatory`). When a mandatory bundle is staged for the next launch:
  - `Koolbase.codePush.hasMandatoryUpdate` returns `true` — poll it on resume to gate your UI.
  - The optional `onMandatoryUpdate` callback on `KoolbaseConfig` fires immediately with `MandatoryUpdateInfo(version, bundleId)`, so you can prompt the user to restart and apply the required update.
- No breaking changes.

## 4.0.0

### Breaking

- Removed the `Koolbase.ota` client (`KoolbaseOtaClient`) and its models
  (`OtaCheckResult`, `OtaProgress`, `OtaDownloadState`). Use `Koolbase.codePush`
  for config/flag/directive overrides, or Koolbase Storage for shipping and
  reading raw files. This consolidates onto a single bundle client — matching the
  React Native SDK and the server, which already use code push exclusively.
- Dropped the `sign_in_with_apple` dependency — it was only used by the removed
  `KoolbaseAppleAuth`. The current `signInWithApple({identityToken})` is
  library-agnostic, so the SDK no longer pulls it. If your app uses Apple
  Sign-In, declare `sign_in_with_apple` in your own `pubspec.yaml`.

## 3.3.0
- Auth exceptions are now selected from the server's stable error `code`
  (with status/message fallback for older servers), retiring brittle message
  string-matching.
- New typed data-layer exceptions — `KoolbaseNotFoundException`,
  `KoolbaseValidationException`, `KoolbasePermissionException`,
  `KoolbaseRateLimitException` — plus a shared `KoolbaseDataException` base.
  Database operations now throw these (code-first) instead of a generic
  `Exception`.
- `KoolbaseConflictException` now exposes the collided `field` when the
  server reports it.
- Fix: `insert` no longer queues a server-rejected write (e.g. a unique
  conflict) as an offline write — 4xx rejections surface immediately; only
  genuine network failures are queued.

## 3.2.0

- Added `KoolbaseConflictException`, thrown by `insert`, `update`, and `upsert` when a write violates a collection's unique constraint (HTTP 409). Catch it to handle duplicates.

## 3.1.1

- Docs: document `upsert` and `deleteWhere` in the README (no code changes).

## 3.1.0

- Added `Koolbase.db.upsert(collection:, match:, data:)` — insert-or-update by a match filter; returns `KoolbaseUpsertResult { record, created }`. Online-only.
- Added `Koolbase.db.deleteWhere(collection:, filters:)` — bulk delete by filter; returns the number of records deleted. Online-only.

## 3.0.0

### Breaking

- **Flat record shape.** `KoolbaseRecord` no longer wraps your fields under a
  `data` envelope. Your fields are now top-level, with system metadata in a
  reserved `$`-prefixed namespace: `$id`, `$createdAt`, `$updatedAt`,
  `$collection`, and `$createdBy` (when set).
- Removed `KoolbaseRecord.projectId` and `KoolbaseRecord.collectionId` —
  internal identifiers are no longer exposed on records.
- Requires a Koolbase server on the flat record contract (shipped alongside
  this release). Older servers return the legacy envelope and will not parse.

### Added

- `record['field']` — direct field access, shorthand for `record.data['field']`.
- `record.collection` — the record's collection name.

### Changed

- Populated/related records (via `populate()`) and realtime payloads now use
  the same flat `$`-shape as direct reads.
- Offline cache (Drift) bumped to schema v2: stale read caches are cleared on
  upgrade so they refetch in the new shape; pending offline writes are preserved.

### Migration

- Remove any `record.projectId` / `record.collectionId` usage — those fields
  are gone.
- `record.data['field']` still works; `record['field']` is the new shorthand.

## 2.11.0

### Added

- **Sign in with Google** — production-ready end-user OAuth via
  `Koolbase.auth.signInWithGoogle(idToken: ..., nonce: ...)`. Routes to
  the server endpoint at `/v1/sdk/auth/oauth/google` with RS256-only
  JWKS verification against Google's certs endpoint, multi-audience
  support (iOS / Android / web client IDs configured per environment),
  15-minute replay defense, and optional nonce check.
- Three new typed exceptions in `auth_exceptions.dart`:
  `GoogleSignInNotConfiguredException`, `InvalidGoogleTokenException`,
  `GoogleEmailRequiredException`. Reuses existing `OAuthEmailConflictException`
  and `UserDisabledException`.

#### Example with the `google_sign_in` package

```dart
import 'package:google_sign_in/google_sign_in.dart';

final googleUser = await GoogleSignIn().signIn();
final googleAuth = await googleUser?.authentication;

final user = await Koolbase.auth.signInWithGoogle(
  idToken: googleAuth!.idToken!,
);
```

### Auto-link policy

Same as Apple Sign-In (v2.10.0). A new Google identity attaches to an
existing user only when BOTH the Google email AND the existing user's
email are verified, AND emails match (case-insensitive). Otherwise
sign-in either creates a new user (no email collision) or surfaces
`OAuthEmailConflictException`.

### Configuration required

Before users can sign in with Google, configure the provider for your
environment. Run this against your Koolbase project's `project_oauth_configs`
(dashboard UI for OAuth config lands in a later release):

```sql
UPDATE project_oauth_configs
   SET google_client_ids = ARRAY[
         '<your-ios-client-id>.apps.googleusercontent.com',
         '<your-android-client-id>.apps.googleusercontent.com',
         '<your-web-client-id>.apps.googleusercontent.com'
       ],
       enabled = true
 WHERE environment_id = '<your-env-id>'
   AND provider = 'google';
```

Get the client IDs from Google Cloud Console under Credentials → OAuth 2.0
Client IDs. You'll need one per platform (iOS, Android, web).

### Coming next

- **React Native SDK v1.11.0** — same surface
- **Dashboard UI** for OAuth config — replaces the SQL workflow

### Documentation

- README rewritten to accurately reflect the v2.10.0 SDK surface. No SDK
  code changes; this release exists to refresh the README rendered on the
  pub.dev package page.
- Removed fictional `Koolbase.auth.signInWithGoogle` reference. Google
  Sign-In is planned for v2.11.0 — noted explicitly in the OAuth section.
- Replaced the deprecated `KoolbaseAppleAuth.signIn()` example with the
  new `Koolbase.auth.signInWithApple(identityToken: ..., nonce: ..., fullName: ...)`
  v2.10.0 API using the `sign_in_with_apple` package.
- Added `Koolbase.auth.authStateChanges.listen()` example.
- Replaced the Firebase/Supabase comparison table with a Koolbase-only
  feature inventory.
- Bumped install snippet from `^2.8.0` to `^2.10.0`.

## 2.10.0
## ✨ New features

**Sign in with Apple — production-ready end-user OAuth.**

After being deprecated in v2.5.0 through v2.9.x (the old implementation
routed to the dashboard OAuth endpoint at `/v1/auth/oauth` and never
created project-scoped end-user sessions), Apple Sign-In is now properly
supported via a dedicated server endpoint at
`/v1/sdk/auth/oauth/apple`.

```dart
// Get the Apple credential using any native Apple Sign-In library
// (sign_in_with_apple, etc.) — the SDK is library-agnostic.
final credential = await SignInWithApple.getAppleIDCredential(
  scopes: [AppleIDAuthorizationScopes.email, AppleIDAuthorizationScopes.fullName],
);

// Pass the credential to Koolbase.
final user = await koolbase.auth.signInWithApple(
  identityToken: credential.identityToken!,
  nonce: credential.nonce,  // optional but recommended (replay defense)
  fullName: credential.givenName != null
      ? AppleFullName(
          givenName: credential.givenName,
          familyName: credential.familyName,
        )
      : null,
);
```

**Server-side verification** runs against the project's configured Bundle
ID via Apple's JWKS — RS256-only, audience-bound to your project's iOS
app, with replay defense (iat max-age of 15min) and optional nonce check.

**Auto-link policy:** A new Apple identity attaches to an existing user
only when BOTH the provider email AND the existing user's email are
verified, AND emails match (case-insensitive). Otherwise sign-in either
creates a new user (no email collision) or surfaces
`OAuthEmailConflictException` (collision but auto-link rule blocked — user
can sign in with existing method and link from settings).

**Four new typed exceptions** for granular error handling:

| Exception | When |
|---|---|
| `AppleSignInNotConfiguredException` | Apple not enabled for this environment in dashboard OAuth config |
| `InvalidAppleTokenException` | Token signature, audience, expiry, replay, or nonce check failed |
| `AppleEmailRequiredException` | Apple didn't return email AND no existing identity. Recovery: revoke this app's Apple ID access in iOS Settings → Apple ID → Sign-In & Security → Apps Using Apple ID |
| `OAuthEmailConflictException` | Email matches existing user but auto-link rule blocked |

### Configuration required

Before users can sign in with Apple, configure the provider for your
environment via direct DB insert against `project_oauth_configs` (the
dashboard UI is on its way — landing in v2.10.1 or v2.11.0):

```sql
INSERT INTO project_oauth_configs (environment_id, provider, bundle_id, enabled)
VALUES ('<your-environment-id>', 'apple', 'com.yourapp.bundle', true);
```

You'll need your iOS app's Bundle ID — it's the audience claim in identity
tokens from native Sign in with Apple, and must match exactly.

### Still deprecated — `KoolbaseAppleAuth.signIn` and `oauthLogin`

These remain deprecated and continue to throw `UnimplementedError`. The
v2.10.0 surface is `koolbase.auth.signInWithApple(...)` on the auth client
— same place as all other auth methods. The class-level
`KoolbaseAppleAuth.signIn(callback)` API from v1.5.0 was a wrong-shape
design (callback-based, locked consumers to a specific native library) and
won't be revived.

### Coming next

- **Dashboard UI** for OAuth config (v2.10.1) — minimal Bundle-ID input,
  enable/disable toggle, validation. Removes the SQL-direct workflow.
- **Google Sign-In** (v2.11.0) — same endpoint pattern at
  `/v1/sdk/auth/oauth/google`
- **GitHub OAuth** (v2.12.0) — code-exchange flow

### 2.9.1

Polish release: configurable HTTP timeout, injectable HTTP client, and a `logout()` that lets you know whether the server-side call succeeded. Also fixes a wiring oversight from v2.9.0: the device metadata headers introduced in that release were not actually being attached to requests — the SDK had the code but no construction site. v2.9.1 wires it through properly.

### Fixed

- **Device metadata headers (from v2.9.0) are now actually attached to authentication requests.** v2.9.0 introduced the `DeviceMetadata` class and the supporting `koolbaseSdkVersion` constant, and `AuthApi` was updated to accept a `DeviceMetadata` instance — but the `Koolbase.initialize()` flow was not updated to construct one and pass it in. As a result, no `x-koolbase-*` headers or structured `User-Agent` were sent on the wire from v2.9.0. v2.9.1 restores the intended behavior. Upgrade from v2.9.0 to get the metadata features described in the v2.9.0 release notes.

### Added (2.9.1)

- **`KoolbaseConfig.authTimeout`** (`Duration`, default 10s): timeout applied to every authentication HTTP request. Tune up for high-latency networks; tune down for fast-fail UX on first-byte latency.
- **`KoolbaseConfig.httpClient`** (`http.Client?`, default null): inject your own HTTP client for logging interception, retry middleware, proxy configuration, or sharing connection pools. The SDK will NOT close a caller-supplied client; the caller owns its lifecycle. Currently scoped to auth requests; other SDK modules (storage, database, realtime, etc.) will adopt this in a future release.
- **`AuthApi.dispose()`** closes the underlying HTTP client iff the SDK owns it. Called automatically by `KoolbaseAuthClient.dispose()` for clean shutdown.

### Changed

- **`KoolbaseAuthClient.logout()`** now returns `Future<bool>` instead of `Future<void>`. The local session is **always cleared** regardless of whether the server-side logout succeeded (intentional best-effort behavior to avoid leaving stale tokens client-side after a network error). The return value indicates whether the server-side call succeeded — `true` if it did (or if there was no access token to invalidate), `false` if the server call failed. Source-compatible for callers ignoring the return value.
- **`KoolbaseAuthClient.dispose()`** now also cascades to `AuthApi.dispose()` so the HTTP client gets closed on shutdown.

### Usage

```dart
// Default: 10s auth timeout, SDK-owned http.Client
await Koolbase.initialize(KoolbaseConfig(
  publicKey: 'pk_live_...',
  baseUrl: 'https://api.koolbase.com',
));

// Custom timeout for slow networks
await Koolbase.initialize(KoolbaseConfig(
  publicKey: 'pk_live_...',
  baseUrl: 'https://api.koolbase.com',
  authTimeout: const Duration(seconds: 30),
));

// Inject your own HTTP client (logging, retries, proxy, etc.)
final myClient = MyLoggingClient();
await Koolbase.initialize(KoolbaseConfig(
  publicKey: 'pk_live_...',
  baseUrl: 'https://api.koolbase.com',
  httpClient: myClient,
));

// Check whether server logout succeeded
final ok = await Koolbase.auth.logout();
if (!ok) {
  // Local session was cleared; server may not be fully aware
}
```

## 2.9.0
A comprehensive overhaul of the authentication module. This release closes seven independent gaps identified by a focused security and reliability audit, adds proper device-attributed session tracking, fixes a refresh-token race that could invalidate concurrent in-flight requests, and honestly deprecates OAuth methods that were never fully wired up on the server side.

## Highlights

- **Pluggable storage**: a new `KoolbaseAuthStorage` abstract interface lets you plug in custom storage backends (compliant encryption layers, web targets, in-memory test mocks). The default `SecureAuthStorage` now persists the full session — access token, refresh token, expiry, and user — not just the refresh token.
- **Offline-aware session restoration**: `restoreSession()` returns a `RestoreResult` enum (`noSession` / `restored` / `expired` / `offline`) so your app can render the correct UI immediately. App launches no longer require a network round-trip to show authenticated state.
- **Single-flight refresh**: concurrent API calls that find an expired token now share one underlying refresh call, fixing a race where parallel refreshes could invalidate each other's tokens.
- **Expanded typed exceptions**: `AccountLockedException`, `RateLimitException`, `UnlockTokenInvalidException`, `TokenRevokedException` — covering brute-force lockouts (HTTP 429), general rate limits, the unlock-email flow, and centrally revoked sessions.
- **Device metadata on every auth request**: a structured `User-Agent` plus `x-koolbase-*` headers (SDK version, platform, app version, stable per-install device label) so the server's sessions infrastructure can attribute activity for the sessions UI, future security alerts, and analytics.

## Added

- `KoolbaseAuthStorage` abstract interface — implement your own to plug in custom auth storage backends.
- `SecureAuthStorage` default implementation backed by `flutter_secure_storage` with explicit iOS Keychain accessibility (`first_unlock_this_device`) and Android EncryptedSharedPreferences.
- `PersistedSession` value class for fully-typed session persistence.
- `RestoreResult` enum returned by `KoolbaseAuthClient.restoreSession()`.
- `KoolbaseAuthClient.unlock(String token)` — consume an unlock token from a brute-force unlock email.
- `DeviceMetadata` class built automatically at `Koolbase.initialize()`; persists a stable per-install device label.
- `koolbaseSdkVersion` constant exported for consumers who need to assert SDK version at runtime.
- New typed exceptions:
  - `AccountLockedException` — brute-force lockout (HTTP 429 + lockout marker). Includes a forward-compatible nullable `lockedUntil` field.
  - `RateLimitException` — general HTTP 429 without the lockout marker.
  - `UnlockTokenInvalidException` — invalid or expired unlock email token (one-shot).
  - `TokenRevokedException` — session has been revoked centrally (distinct from `SessionExpiredException`).

### Changed

- **`KoolbaseAuthClient.restoreSession()`** signature changed from `Future<void>` to `Future<RestoreResult>`. Source-compatible for callers ignoring the return value; callers wanting offline-aware UI should branch on the enum.
- **`AuthApi`** constructor is no longer `const` — it now accepts optional `DeviceMetadata`. Source-compatible for code that doesn't use the `const` keyword (the default in most apps).
- **`KoolbaseAuthClient.refreshSession()`** and the internal `_ensureValidToken()` go through a single-flight refresh path; concurrent callers share one underlying refresh.
- Every authenticated request now carries `User-Agent`, `x-koolbase-sdk`, `x-koolbase-sdk-version`, `x-koolbase-platform`, `x-koolbase-platform-version`, `x-koolbase-app-version`, and `x-koolbase-device-label` headers.

### Fixed

- **Refresh-token race**: parallel API calls hitting an expired token no longer trigger competing refresh calls. Server-side refresh-token rotation no longer invalidates peer in-flight tokens.
- **Offline launch**: `restoreSession()` previously cleared all auth state on any error including network failures, silently logging users out. It now distinguishes auth rejection from network errors and keeps optimistic state in the offline case.
- **401-on-refresh**: refresh failures returning HTTP 401 previously surfaced as `InvalidCredentialsException` ("wrong password"). They now correctly throw `SessionExpiredException`.
- **Profile updates not persisting**: `updateProfile()`, `getCurrentUser()`, and `linkPhone()` updated in-memory state but didn't re-persist the user. Changes were lost on app restart. Now persisted via a new internal helper.
- **`linkPhone` listener not firing**: profile updates after phone linking now correctly emit on `authStateChanges`.
- **`forgotPassword` silently swallowed errors**: now properly checks the response status and surfaces errors as typed exceptions.

### Deprecated

- **OAuth methods**: `KoolbaseAuthClient.oauthLogin()`, `AuthApi.oauthLogin()`, and `KoolbaseAppleAuth.signIn()`. The previous implementations targeted `/v1/auth/oauth` — the dashboard's developer OAuth handler — which never created project-scoped sessions for end-users. All three methods now throw `UnimplementedError`. Proper end-user OAuth endpoints (`/v1/sdk/auth/oauth/apple`, `/google`, `/github`) are tracked for v2.10.x. Use `KoolbaseAuthClient.login()` with email/password until then.
- **`AuthStorage`** class: replaced by `SecureAuthStorage`. The old class remains as a `@Deprecated` subclass for source compatibility and will be removed in v3.0.0.

### Migration

**If you construct `AuthStorage` directly:**

```dart
// Before
final client = KoolbaseAuthClient(api: api, storage: AuthStorage());

// After (recommended — uses the default)
final client = KoolbaseAuthClient(api: api);

// Or explicit
final client = KoolbaseAuthClient(api: api, storage: SecureAuthStorage());
```

**If you handle `restoreSession()`:**

```dart
// Before
await Koolbase.auth.restoreSession();
if (Koolbase.auth.isAuthenticated) {
  // Show app
} else {
  // Show login
}

// After (recommended — branch on outcome)
final result = await Koolbase.auth.restoreSession();
switch (result) {
  case RestoreResult.noSession:
    // Show login
  case RestoreResult.restored:
    // Show app
  case RestoreResult.expired:
    // Show login with "session expired" message
  case RestoreResult.offline:
    // Show app optimistically; retry refresh when network returns
}
```

**If you call `oauthLogin()` or `KoolbaseAppleAuth.signIn()`:**

These now throw `UnimplementedError`. End-user OAuth is blocked on a server-side endpoint that ships in v2.10.x. Use email/password authentication via `KoolbaseAuthClient.login()` for now.

**If you catch generic `KoolbaseAuthException` for lockout or rate-limit cases:**

Consider catching the more specific types now:

```dart
try {
  await Koolbase.auth.login(email: email, password: password);
} on AccountLockedException {
  // Show "account temporarily locked" UI; offer "unlock via email" path
} on RateLimitException {
  // Show "too many attempts, please wait" UI
} on InvalidCredentialsException {
  // Show "wrong email or password"
}
```

### Internal

- `KoolbaseAuthClient` no longer imports `package:flutter/material.dart` (was only needed for `debugPrint` in OAuth error paths, which are now deprecated stubs).
- New `lib/src/auth/device_metadata.dart` module.

## 2.8.0
- **Functions:** Authenticated invocations now forward the signed-in user's session automatically.
  - When a user is signed in via `Koolbase.auth`, calls to `Koolbase.functions.invoke()` include their access token in the request.
  - Functions receive caller identity via `ctx.auth` — a map with `user_id` (string or null) and `is_authenticated` (bool).
  - Unauthenticated invokes continue to work; Functions decide whether they require auth and respond with `AUTH_REQUIRED` if needed.
  - Token refresh is handled transparently — the next invoke after a refresh uses the fresh token without any client-side wiring.
- Backwards compatible: no breaking changes. Existing code paths continue to work.

## 2.7.0

### Phone + OTP authentication

Sign users in with their phone number — for emerging markets and apps where email isn't the primary identifier.

New methods on `Koolbase.auth`:

- `sendOtp({required String phoneNumber})` — sends a 6-digit OTP to an E.164 phone number, returns the expiry timestamp.
- `verifyOtp({required String phoneNumber, required String code})` — verifies the code and signs the user in (creates the account if new). Returns `PhoneVerifyResult` with an `isNewUser` flag for routing first-time users to onboarding.
- `linkPhone({required String phoneNumber, required String code})` — links a phone number to an already-authenticated user.

New types: `OtpSendResult`, `PhoneVerifyResult`.

`KoolbaseUser` now exposes `phoneNumber` and `phoneVerified` fields.

New exceptions: `InvalidPhoneNumberException`, `OtpExpiredException`, `OtpInvalidException`, `OtpMaxAttemptsException`, `OtpRateLimitException`, `PhoneAlreadyLinkedException`, `SmsConfigMissingException`.

Phone numbers must be in E.164 format (e.g. `+233244000000`). Configure your SMS provider (Twilio, Africa's Talking, or Hubtel) in the Koolbase dashboard before using.

## 2.6.4

- README update — full feature documentation

## 2.6.3

- Updated drift to ^2.31.0
- Updated drift_flutter to ^0.2.8

## 2.6.2

- Updated dependencies to latest versions
- Fixed static analysis warnings
- Removed deprecated encryptedSharedPreferences parameter

## 2.6.1

- README update — Logic Engine v2 operators

## 2.6.0

### Logic Engine v2 — Richer conditions

New operators:

- `gte` — greater than or equals
- `lte` — less than or equals
- `contains` — string or list contains value
- `starts_with` — string starts with
- `ends_with` — string ends with
- `in_list` — value is in a list
- `not_in_list` — value is not in a list
- `between` — numeric value in range [min, max]
- `is_true` — value is boolean true
- `is_false` — value is boolean false
- `not_exists` — value is null or missing

All operators work with AND/OR condition groups.

### Example

```json
{
  "op": "and",
  "conditions": [
    { "op": "gte", "left": { "from": "context.usage" }, "right": 5 },
    { "op": "in_list", "left": { "from": "context.plan" }, "right": ["free", "trial"] }
  ]
}
```

## 2.5.1

- README update — added Sign in with Apple section

## 2.5.0

### Sign in with Apple

- Added `KoolbaseAppleAuth.signIn()` — Sign in with Apple for Flutter
- Added `KoolbaseAuthClient.oauthLogin()` — unified OAuth login method
- Added `AuthApi.oauthLogin()` — server-side Apple identity token verification
- Apple identity token verified server-side using Apple's JWKS endpoint
- Supports email relay addresses from Apple private email relay

### Usage

```dart
import 'package:koolbase_flutter/koolbase_flutter.dart';

final session = await KoolbaseAppleAuth.signIn();
if (session != null) {
  print('Signed in: \${session['user']['email']}');
}
```

### Setup required

Add `sign_in_with_apple` to your pubspec.yaml and configure your App ID in the Apple Developer portal.

## 2.4.0

### Koolbase Cloud Messaging

- Added `KoolbaseMessaging` — push notification delivery via FCM
- Added `Koolbase.messaging.registerToken(token, platform)` — register FCM device token with Koolbase
- Added `Koolbase.messaging.send(to, title, body, data)` — send push notification to a specific device
- `KoolbaseConfig` extended with `messagingEnabled` parameter (default: true)
- Device ID automatically attached to token registration

### Usage

```dart
// After obtaining FCM token from firebase_messaging
final fcmToken = await FirebaseMessaging.instance.getToken();
await Koolbase.messaging.registerToken(
  token: fcmToken!,
  platform: 'android', // or 'ios'
);

// Send to a specific device
await Koolbase.messaging.send(
  to: deviceToken,
  title: 'Your order is ready',
  body: 'Pick up at counter 3',
  data: {'order_id': '123'},
);
```

### Setup required

Add your FCM server key as a project secret named `FCM_SERVER_KEY` in the Koolbase dashboard.

## 2.3.1

- Updated README — added Code Push, Analytics, Logic Engine sections, comparison table, clearer get started guide

## 2.3.0

### Koolbase Analytics

- Added `KoolbaseAnalyticsClient` — event tracking with batched flush
- Added `Koolbase.analytics` — top-level static accessor
- Added `Koolbase.analytics.track(eventName, properties)` — custom event tracking
- Added `Koolbase.analytics.screenView(screenName)` — screen view tracking
- Added `Koolbase.analytics.setUserProperty(key, value)` — user property management
- Added `Koolbase.analytics.identify(userId)` — attach authenticated user to events
- Added `Koolbase.analytics.reset()` — clear user identity on logout
- Added `KoolbaseNavigatorObserver` — auto screen tracking via Flutter navigator
- Auto events: `app_open`, `screen_view`, `session_end`
- Batch flush: every 30 seconds, on background, on close, or when 20 events queued
- Events retry on network failure — re-queued up to batch size limit
- `KoolbaseConfig` extended with `analyticsEnabled` parameter (default: true)

### Usage

```dart
// Auto screen tracking
MaterialApp(
  navigatorObservers: [
    KoolbaseNavigatorObserver(client: Koolbase.analytics),
  ],
)

// Manual tracking
Koolbase.analytics.track('purchase', properties: {
  'value': 1200,
  'currency': 'GHS',
});

// User identity
Koolbase.analytics.identify(user.id);
Koolbase.analytics.setUserProperty('plan', 'pro');

// Flush on app background
Koolbase.analytics.flush();
```

## 2.2.0

### Logic Engine v1 — Event-Driven Flows

- Added `FlowExecutor` — safe, deterministic runtime for evaluating flow node trees
- Added `FlowContext` — resolves data from context, config, and flags with dot-notation support
- Added `FlowResult` — typed result with event name, args, and error state
- Supported node types: `if`, `sequence`, `event` (terminal), `set`
- Supported operators: `eq`, `neq`, `gt`, `lt`, `and`, `or`, `exists`
- Supported data sources: `context` (app-provided), `config` (bundle), `flags` (bundle)
- `BundlePayload` extended with `flows` field — `Map<String, dynamic>` defaulting to `{}`
- `KoolbaseDynamicScreen` now auto-executes flows on rfw events — if a flow emits a new event, that event is passed to `onEvent` instead
- `Koolbase.executeFlow()` — top-level static accessor
- `KoolbaseCodePushClient.executeFlow()` — direct client access
- `KoolbaseScreenClient` abstract interface extended with `executeFlow()`

### Usage

```dart
// In your bundle's flows.json
{
  "on_checkout_tap": {
    "type": "if",
    "condition": {
      "op": "eq",
      "left": { "from": "context.plan" },
      "right": "free"
    },
    "then": { "type": "event", "name": "show_upgrade" },
    "else": { "type": "event", "name": "go_checkout" }
  }
}

// In your app — flows execute automatically from KoolbaseDynamicScreen events
// Or call directly:
final result = Koolbase.executeFlow(
  flowId: 'on_checkout_tap',
  context: { 'plan': user.plan },
);
if (result.hasEvent) {
  Navigator.pushNamed(context, result.eventName!);
}
```

## 2.1.0

### Layer 2 — Server-Driven UI via rfw

- Added `KoolbaseDynamicScreen` — drop-in widget that renders server-defined UI from the active bundle
- Added `KoolbaseCodePushScope` — InheritedWidget that wires the code push client into the widget tree
- Added `KoolbaseRfwWidget` — registration type for custom widgets in the rfw runtime
- Added default widget library: Column, Row, Stack, Container, Padding, SizedBox, Expanded, Center, Text, ElevatedButton, TextButton, OutlinedButton, Card, Divider, CircularProgressIndicator, KoolbaseText, KoolbaseButton, KoolbaseSpacer, KoolbaseBadge
- Added `ScreenResolver` — extracts and caches rfw binaries from the active bundle zip
- Bundle payload now supports `screens` field — map of screenId to .rfw filename
- `KoolbaseDynamicScreen` guarantees: never crash, never block, never surprise — all failures fall back to the local widget
- Fixed: `KoolbaseCodePushScope.of(context)` moved to `didChangeDependencies` to avoid initState context restrictions

### Usage

```dart
// Wrap your app with KoolbaseCodePushScope
KoolbaseCodePushScope(
  client: Koolbase.codePush,
  child: MyApp(),
)

// Drop KoolbaseDynamicScreen anywhere
KoolbaseDynamicScreen(
  screenId: 'onboarding',
  data: {'username': user.name},
  onEvent: (name, args) {
    if (name == 'get_started') Navigator.pushNamed(context, '/home');
  },
  fallback: const OnboardingScreen(),
)
```

## 2.0.0

### Code Push — Runtime Bundle Delivery

- Added `KoolbaseCodePushClient` — full bundle lifecycle management (check, download, verify, cache, activate)
- Added `BundleCache` — four-slot cache system (pending, ready, active, archive)
- Added `BundleVerifier` — sha256 checksum verification on every download
- Added `KoolbaseUpdater` — background check and download on cold launch
- Added `BundleLoader` — promotes ready bundles to active, handles rollback
- Added `RuntimeOverrideEngine` — merges bundle config and flags with merge precedence: app defaults → Remote Config → Runtime Bundle
- `Koolbase.configInt()`, `configString()`, `configDouble()`, `configBool()` — now transparently return bundle values when a bundle is active
- `Koolbase.isEnabled()` — now checks bundle flag overrides first
- `KoolbaseConfig` — new `codePushChannel` parameter (default: `'stable'`)
- `Koolbase.codePush` — new static accessor for the code push client

### Migration from 1.x

Add `codePushChannel` to your `KoolbaseConfig` if you want to subscribe to a specific channel:

```dart
await Koolbase.initialize(KoolbaseConfig(
  publicKey: 'pk_live_xxx',
  baseUrl: 'https://api.koolbase.com',
  codePushChannel: 'stable', // new — defaults to 'stable'
));
```

No other breaking changes.

## 1.9.0

- **Functions:** Added Dart runtime support
  - New `FunctionRuntime` enum — `FunctionRuntime.deno` and `FunctionRuntime.dart`
  - New `deploy()` method — deploy functions directly from Flutter
  - Fixed `invoke()` request body format

## 1.8.0

- **Database:** Offline-first support powered by Drift
  - Cache-first reads — instant UI, background network refresh
  - Optimistic writes — insert locally, sync when online
  - Auto-sync on network reconnect via connectivity_plus
  - Manual `Koolbase.db.syncPendingWrites()`
  - `QueryResult.isFromCache` flag
  - Write queue with max 3 retries before dropping
  - User-scoped cache — no cross-user data leakage

## 1.7.0

- **Database:** Added `.populate()` support on query builder for relational data
  - Fetch related records from other collections in a single query
  - Usage: `.populate(['author_id:users', 'category_id:categories'])`
  - Populated records are injected into `data` with the `_id` suffix removed (e.g. `author_id` → `author`)

## 1.6.0

- Full BaaS feature set — auth, database, storage, realtime, functions, feature flags, remote config, version enforcement, OTA updates

## 1.5.0

- **OTA Updates:** Added `Koolbase.ota` — over-the-air bundle updates for Flutter apps

## 1.4.0

- **Realtime:** Added `Koolbase.realtime` — WebSocket realtime SDK
  - `Koolbase.realtime.on(projectId, collection)` — stream of all events
  - `Koolbase.realtime.onRecordCreated(projectId, collection)` — stream of new records
  - `Koolbase.realtime.onRecordUpdated(projectId, collection)` — stream of updated records
  - `Koolbase.realtime.onRecordDeleted(projectId, collection)` — stream of deleted record IDs
  - `Koolbase.realtime.connectionState` — stream of connection status (true/false)
  - `Koolbase.realtime.setToken(token)` — set auth token for subscriptions
  - Auto-reconnect with 3 second backoff
  - Reference-counted subscriptions — safe for multiple listeners

## 1.3.0

- **Database:** Added `Koolbase.db` — database SDK
  - `Koolbase.db.collection('name').get()` — query records with fluent builder
  - `Koolbase.db.collection('name').where('field', isEqualTo: value).limit(20).get()`
  - `Koolbase.db.insert(collection: 'name', data: {...})` — insert records
  - `Koolbase.db.doc(id).get()` — fetch single record
  - `Koolbase.db.doc(id).update({...})` — patch record fields
  - `Koolbase.db.doc(id).delete()` — soft delete record
  - `KoolbaseRecord`, `KoolbaseCollection`, `QueryResult` models
  - Collection-level permission enforcement (public, authenticated, owner)

## 1.2.0

- **Storage:** Added `Koolbase.storage` — file storage SDK
  - `upload()` — upload files directly to Cloudflare R2 via presigned URLs
  - `getDownloadUrl()` — get signed download URLs for private files
  - `delete()` — delete files from storage
  - `KoolbaseObject`, `KoolbaseBucket`, `UploadResult` models
  - Three-step upload flow: get URL → upload → confirm

## 1.1.0

- **Auth:** Added `Koolbase.auth` — full authentication SDK
  - `signUp`, `login`, `logout`, `forgotPassword`, `resetPassword`, `verifyEmail`
  - `currentUser`, `isAuthenticated`, `authStateChanges` stream
  - Automatic session restoration on app start
  - Secure token storage via `flutter_secure_storage`
  - JWT access tokens with automatic refresh
  - `KoolbaseUser`, `AuthSession` models
  - `KoolbaseAuthException` and typed exceptions

## 1.0.0

- Initial release
- Feature flags with rollout percentages and kill switches
- Remote config (string, int, double, bool, map)
- Version enforcement with force/soft update policies
- Offline support with local cache
- Background polling
