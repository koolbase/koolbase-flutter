/// Asking "how many" and "how much" over a collection, correctly.
///
/// Correct means the WHOLE authorized set -- never the first page -- with
/// the caller's read rule applied inside the query, and never a bare
/// number: collections are schemaless, so a total that quietly excluded
/// three malformed rows would be a wrong number that looks right. Every
/// result carries its accounting.
///
/// ```dart
/// final r = await Koolbase.db.aggregate(
///   KoolbaseAggregate(
///     collection: 'orders',
///     groupBy: KoolbaseGroupBy.month('created_at', timezone: 'Africa/Accra'),
///     measures: [KoolbaseMeasure.sum('total', as: 'revenue')],
///   ),
/// );
/// for (final g in r.groups) {
///   print('${g.category}: ${g.values['revenue']}');
/// }
/// if (r.accounting['revenue']!.skipped > 0) {
///   // some orders had a total that was not a number -- say so
/// }
/// ```
library;

import 'kb_where.dart';

/// One aggregation request.
class KoolbaseAggregate {
  final String collection;

  /// AND-ed record filters on top of the read rule.
  final List<KoolbaseAggregateFilter> where;

  /// The typed filter a list's query takes ([KoolbaseQuery.filter]): and/or
  /// groups, ranges, dates, [KbValue.now] -- so "upcoming events" counts
  /// what the list shows. Never with [where].
  final KbWhere? filter;

  /// The IANA zone [filter]'s relative times resolve in (start of today,
  /// say). Absent: the server's default, as for a query without one.
  final String? timezone;

  /// Absent means one group: the measures over everything.
  final KoolbaseGroupBy? groupBy;

  /// At least one.
  final List<KoolbaseMeasure> measures;

  /// Values the server works out from the measures, exactly and in one
  /// place, so an app does no arithmetic of its own. At most 8. A request
  /// with [derived] or [compare] reads what the caller may read: it is
  /// never answered on a collection's wider Count rule.
  final List<KoolbaseDerived> derived;

  /// The same measures over the period before, in one request.
  final KoolbaseCompare? compare;

  const KoolbaseAggregate({
    required this.collection,
    this.where = const [],
    this.filter,
    this.timezone,
    this.groupBy,
    required this.measures,
    this.derived = const [],
    this.compare,
  });

  Map<String, dynamic> toJson() {
    if (filter != null && where.isNotEmpty) {
      throw ArgumentError(
          'KoolbaseAggregate: send filter or where, not both');
    }
    return {
        'collection': collection,
        if (where.isNotEmpty) 'where': [for (final f in where) f.toJson()],
        if (filter != null) 'where': filter!.toJson(),
        if (filter != null && timezone != null) 'timezone': timezone,
        if (groupBy != null) 'group_by': groupBy!.toJson(),
        'measures': [for (final m in measures) m.toJson()],
        if (derived.isNotEmpty) 'derived': [for (final d in derived) d.toJson()],
        if (compare != null) 'compare': compare!.toJson(),
      };
  }
}

/// A value derived from a request's measures. An operand is a measure's
/// name ([KoolbaseMeasure.as]); `previous: true` reads its value over the
/// previous window of a [KoolbaseCompare].
class KoolbaseDerived {
  final String as;
  final String op;
  final String a;
  final bool aPrevious;
  final String? b;
  final bool bPrevious;

  const KoolbaseDerived._(this.as, this.op, this.a, this.b,
      {this.aPrevious = false, this.bPrevious = false});

  /// a minus b.
  const KoolbaseDerived.difference(String a, String b,
      {required String as, bool aPrevious = false, bool bPrevious = false})
      : this._(as, 'difference', a, b, aPrevious: aPrevious, bPrevious: bPrevious);

  /// a divided by b.
  const KoolbaseDerived.ratio(String a, String b,
      {required String as, bool aPrevious = false, bool bPrevious = false})
      : this._(as, 'ratio', a, b, aPrevious: aPrevious, bPrevious: bPrevious);

  /// The change from b to a, as a fraction: 0.25 is up 25%.
  const KoolbaseDerived.percentChange(String a, String b,
      {required String as, bool aPrevious = false, bool bPrevious = false})
      : this._(as, 'percent_change', a, b, aPrevious: aPrevious, bPrevious: bPrevious);

  /// [measure]'s change from the previous window of the comparison.
  const KoolbaseDerived.changeFromPrevious(String measure, {required String as})
      : this._(as, 'percent_change', measure, measure, bPrevious: true);

  /// A group's value over the same measure across every group.
  const KoolbaseDerived.shareOfTotal(String measure, {required String as})
      : this._(as, 'share_of_total', measure, null);

  static Object _operand(String measure, bool previous) =>
      previous ? {'measure': measure, 'period': 'previous'} : measure;

  Map<String, dynamic> toJson() => {
        'as': as,
        'op': op,
        'a': _operand(a, aPrevious),
        if (b != null) 'b': _operand(b!, bPrevious),
      };
}

/// The period a [KoolbaseAggregate] is compared over. [field] is a declared
/// date or date-and-time field, or `created_at`. [timezone] (IANA) is
/// required: it decides where a day and a month begin.
class KoolbaseCompare {
  final String field;
  final Object _period;
  final String timezone;

  const KoolbaseCompare._(this.field, this._period, this.timezone);

  /// Today so far, against yesterday up to the same time.
  const KoolbaseCompare.day(String field, {required String timezone})
      : this._(field, 'day', timezone);

  /// This week so far (from Monday), against the same days of last week.
  const KoolbaseCompare.week(String field, {required String timezone})
      : this._(field, 'week', timezone);

  /// This month so far, against the same days of last month.
  const KoolbaseCompare.month(String field, {required String timezone})
      : this._(field, 'month', timezone);

  const KoolbaseCompare.quarter(String field, {required String timezone})
      : this._(field, 'quarter', timezone);

  const KoolbaseCompare.year(String field, {required String timezone})
      : this._(field, 'year', timezone);

  /// The [days] days up to now, against the [days] before them.
  KoolbaseCompare.lastDays(String field, int days, {required String timezone})
      : this._(field, {'last_days': days}, timezone);

  /// A range, against one of the same length just before it. [from] and
  /// [to] are dates (2026-11-07) or dates and times with their zone.
  KoolbaseCompare.range(String field, String from, String to,
      {required String timezone})
      : this._(field, {'from': from, 'to': to}, timezone);

  Map<String, dynamic> toJson() =>
      {'field': field, 'period': _period, 'timezone': timezone};
}

/// A derived answer: its exact value as a decimal string, or why there is
/// none. [reason] is one of: no_value (an operand had nothing to count),
/// zero_denominator, new (a change from 0 to above 0: show "New", never a
/// percentage), no_change (from 0 to 0; the value is "0"), no_prior_data
/// (nothing at all before the current period, so there is no comparison).
class KoolbaseDerivedValue {
  final String? value;
  final String? reason;
  const KoolbaseDerivedValue({this.value, this.reason});

  factory KoolbaseDerivedValue.fromJson(Map<String, dynamic> j) =>
      KoolbaseDerivedValue(
          value: j['value'] as String?, reason: j['reason'] as String?);
}

/// What a comparison compared, to caption it truthfully. Each window
/// includes its start and not its end.
class KoolbasePeriods {
  final DateTime currentFrom, currentTo, previousFrom, previousTo;

  /// A calendar period still running: the previous window is the same
  /// elapsed span of the period before, not the whole of it.
  final bool partial;

  const KoolbasePeriods({
    required this.currentFrom,
    required this.currentTo,
    required this.previousFrom,
    required this.previousTo,
    required this.partial,
  });

  factory KoolbasePeriods.fromJson(Map<String, dynamic> j) {
    DateTime at(String window, String end) =>
        DateTime.parse((j[window] as Map<String, dynamic>)[end] as String);
    return KoolbasePeriods(
      currentFrom: at('current', 'from'),
      currentTo: at('current', 'to'),
      previousFrom: at('previous', 'from'),
      previousTo: at('previous', 'to'),
      partial: j['partial'] == true,
    );
  }
}

class KoolbaseAggregateFilter {
  final String field;

  /// eq | neq | in | gt | gte | lt | lte
  final String op;
  final Object? value;

  const KoolbaseAggregateFilter(this.field, this.op, this.value);

  Map<String, dynamic> toJson() => {'field': field, 'op': op, 'value': value};
}

/// The category axis: a field's value, or a calendar bucket of a
/// timestamp field.
///
/// A bucket REQUIRES a timezone. "Midnight" means nothing without one,
/// and Africa/Accra and UTC disagree about which day a 23:30 sale
/// belongs to. The API refuses a bucket without one; this constructor
/// makes the omission impossible to write.
class KoolbaseGroupBy {
  final String field;
  final String? bucket;
  final String? timezone;

  const KoolbaseGroupBy.field(this.field)
      : bucket = null,
        timezone = null;

  const KoolbaseGroupBy.day(this.field, {required String this.timezone})
      : bucket = 'day';
  const KoolbaseGroupBy.week(this.field, {required String this.timezone})
      : bucket = 'week';
  const KoolbaseGroupBy.month(this.field, {required String this.timezone})
      : bucket = 'month';
  const KoolbaseGroupBy.year(this.field, {required String this.timezone})
      : bucket = 'year';

  Map<String, dynamic> toJson() => {
        'field': field,
        if (bucket != null) 'bucket': bucket,
        if (timezone != null) 'timezone': timezone,
      };
}

/// One number per group.
class KoolbaseMeasure {
  final String? field;

  /// count | sum | avg | min | max | sum_product
  final String aggregate;

  /// The key it comes back under in [KoolbaseAggregateGroup.values].
  final String as;

  /// sum_product: the second field. Each record contributes [field] times
  /// [by], and counts only when both are numbers.
  final String? by;

  /// sum_product: 100 when [by] is a percentage stored 0 to 100, so 40
  /// multiplies as 0.4. Not needed when the field is declared a percent or
  /// probability: its declared scale is used.
  final int? byScale;

  const KoolbaseMeasure._(this.field, this.aggregate, this.as,
      {this.by, this.byScale});

  /// Counts RECORDS, so it needs no field and skips nothing.
  const KoolbaseMeasure.count({required String as}) : this._(null, 'count', as);
  const KoolbaseMeasure.sum(String field, {required String as})
      : this._(field, 'sum', as);
  const KoolbaseMeasure.avg(String field, {required String as})
      : this._(field, 'avg', as);
  const KoolbaseMeasure.min(String field, {required String as})
      : this._(field, 'min', as);
  const KoolbaseMeasure.max(String field, {required String as})
      : this._(field, 'max', as);

  /// The weighted sum: [field] times [by], added up over the records where
  /// both are numbers -- amount times probability. A record missing either
  /// is skipped and reported, never taken as 0 or 1.
  const KoolbaseMeasure.sumProduct(String field, String by,
      {required String as, int? byScale})
      : this._(field, 'sum_product', as, by: by, byScale: byScale);

  Map<String, dynamic> toJson() => {
        if (field != null) 'field': field,
        'aggregate': aggregate,
        if (by != null) 'by': by,
        if (byScale != null) 'by_scale': byScale,
        'as': as,
      };
}

/// The whole answer, including what could not be counted.
class KoolbaseAggregateResult {
  /// One per category, sorted, or exactly one with an empty category
  /// when there was no groupBy.
  final List<KoolbaseAggregateGroup> groups;

  /// Records that matched the read rule and filters: the denominator.
  final int matched;

  /// Per measure name: how many records contributed and how many were
  /// skipped. Skipped is not an error. It is what you need to decide
  /// whether the number means what it appears to mean.
  final Map<String, KoolbaseAggregateAccounting> accounting;

  /// True when the groupBy produced more categories than allowed and
  /// the whole request was refused. [groups] is EMPTY when this is set:
  /// a partial set drawn as the whole would be exactly the wrong number
  /// this API exists to prevent.
  final bool tooManyGroups;

  /// The collection's count minimum (#299), when [matched] was below it:
  /// the number is not said. [matched] is then 0, [accounting] is empty, and
  /// what to show is "Fewer than [fewerThan]" -- never 0. Only a count that
  /// sees beyond what the caller may read, under the collection's Count rule.
  final int? fewerThan;

  /// With a comparison: the two windows that were compared.
  final KoolbasePeriods? periods;

  /// With a comparison: records matched in the previous window, and its
  /// accounting per measure.
  final int? previousMatched;
  final Map<String, KoolbaseAggregateAccounting>? previousAccounting;

  /// With a comparison: false when nothing the caller may read lies before
  /// the current period at all -- "this did not exist last month", as
  /// distinct from "nothing was sold last month".
  final bool? hasPriorData;

  const KoolbaseAggregateResult({
    required this.groups,
    required this.matched,
    required this.accounting,
    this.tooManyGroups = false,
    this.fewerThan,
    this.periods,
    this.previousMatched,
    this.previousAccounting,
    this.hasPriorData,
  });

  factory KoolbaseAggregateResult.fromJson(Map<String, dynamic> j) =>
      KoolbaseAggregateResult(
        groups: [
          for (final g in (j['groups'] as List<dynamic>? ?? const []))
            KoolbaseAggregateGroup.fromJson(g as Map<String, dynamic>),
        ],
        matched: (j['matched'] as num?)?.toInt() ?? 0,
        accounting: {
          for (final e
              in (j['accounting'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: KoolbaseAggregateAccounting.fromJson(
                e.value as Map<String, dynamic>),
        },
        tooManyGroups: j['too_many_groups'] == true,
        fewerThan: (j['fewer_than'] as num?)?.toInt(),
        periods: j['periods'] is Map<String, dynamic>
            ? KoolbasePeriods.fromJson(j['periods'] as Map<String, dynamic>)
            : null,
        previousMatched: (j['previous_matched'] as num?)?.toInt(),
        previousAccounting: j['previous_accounting'] is Map<String, dynamic>
            ? {
                for (final e
                    in (j['previous_accounting'] as Map<String, dynamic>).entries)
                  e.key: KoolbaseAggregateAccounting.fromJson(
                      e.value as Map<String, dynamic>),
              }
            : null,
        hasPriorData: j['has_prior_data'] as bool?,
      );
}

class KoolbaseAggregateGroup {
  /// The field's value, or the bucket start as an ISO 8601 local time.
  /// Records with no value for the field group under '' -- reported,
  /// not hidden.
  final String category;

  /// Keyed by [KoolbaseMeasure.as]. A null value is a group where every
  /// record was skipped for that measure: nothing to sum, which is
  /// different from a sum of zero.
  final Map<String, double?> values;

  /// Every value as an exact decimal string, computed without floating
  /// point: "1234.50", never 1234.4999999. Same keys and the same nulls as
  /// [values]. Read money from here and format the string; do not parse it
  /// to a double first. A sum, min, max and sum_product are exact; an
  /// average is given to 12 decimal places; a count is an integer. Empty
  /// against an API from before exact totals.
  final Map<String, String?> exact;

  /// The collection's count minimum (#299), when this group's count was
  /// below it: every value is null, and what to show is "Fewer than
  /// [fewerThan]" -- never 0, and never nothing.
  final int? fewerThan;

  /// With a comparison: the measures over the previous window, as doubles
  /// and as exact decimal strings.
  final Map<String, double?>? previousValues;
  final Map<String, String?>? previousExact;

  /// Each derived value, keyed by [KoolbaseDerived.as]. Empty without any.
  final Map<String, KoolbaseDerivedValue> derived;

  const KoolbaseAggregateGroup({
    required this.category,
    required this.values,
    this.exact = const {},
    this.fewerThan,
    this.previousValues,
    this.previousExact,
    this.derived = const {},
  });

  factory KoolbaseAggregateGroup.fromJson(Map<String, dynamic> j) =>
      KoolbaseAggregateGroup(
        category: j['category'] as String? ?? '',
        values: {
          for (final e in (j['values'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: (e.value as num?)?.toDouble(),
        },
        exact: {
          for (final e in (j['exact'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: e.value as String?,
        },
        fewerThan: (j['fewer_than'] as num?)?.toInt(),
        previousValues: j['previous'] is Map<String, dynamic>
            ? {
                for (final e in (((j['previous'] as Map<String, dynamic>)['values'])
                            as Map<String, dynamic>? ??
                        const {})
                    .entries)
                  e.key: (e.value as num?)?.toDouble(),
              }
            : null,
        previousExact: j['previous'] is Map<String, dynamic>
            ? {
                for (final e in (((j['previous'] as Map<String, dynamic>)['exact'])
                            as Map<String, dynamic>? ??
                        const {})
                    .entries)
                  e.key: e.value as String?,
              }
            : null,
        derived: {
          for (final e in (j['derived'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: KoolbaseDerivedValue.fromJson(e.value as Map<String, dynamic>),
        },
      );
}

class KoolbaseAggregateAccounting {
  final int counted;
  final int skipped;

  /// Present when [skipped] > 0: 'missing', 'not_numeric', or 'mixed'.
  final String? skippedReason;

  /// sum_product only, when [skipped] > 0: how many skipped records had no
  /// usable number in each of its two fields. A record lacking both counts
  /// under both.
  final Map<String, int>? skippedByField;

  const KoolbaseAggregateAccounting({
    required this.counted,
    required this.skipped,
    this.skippedReason,
    this.skippedByField,
  });

  factory KoolbaseAggregateAccounting.fromJson(Map<String, dynamic> j) =>
      KoolbaseAggregateAccounting(
        counted: (j['counted'] as num?)?.toInt() ?? 0,
        skipped: (j['skipped'] as num?)?.toInt() ?? 0,
        skippedReason: j['skipped_reason'] as String?,
        skippedByField: j['skipped_by_field'] is Map
            ? {
                for (final e in (j['skipped_by_field'] as Map).entries)
                  '${e.key}': (e.value as num).toInt(),
              }
            : null,
      );
}
