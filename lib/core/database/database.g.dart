// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'database.dart';

// ignore_for_file: type=lint
class $ChargesTable extends Charges with TableInfo<$ChargesTable, Charge> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ChargesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _startTimeMeta =
      const VerificationMeta('startTime');
  @override
  late final GeneratedColumn<DateTime> startTime = GeneratedColumn<DateTime>(
      'start_time', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endTimeMeta =
      const VerificationMeta('endTime');
  @override
  late final GeneratedColumn<DateTime> endTime = GeneratedColumn<DateTime>(
      'end_time', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _energyKwhMeta =
      const VerificationMeta('energyKwh');
  @override
  late final GeneratedColumn<double> energyKwh = GeneratedColumn<double>(
      'energy_kwh', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _peakPowerKwMeta =
      const VerificationMeta('peakPowerKw');
  @override
  late final GeneratedColumn<double> peakPowerKw = GeneratedColumn<double>(
      'peak_power_kw', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _durationMinutesMeta =
      const VerificationMeta('durationMinutes');
  @override
  late final GeneratedColumn<int> durationMinutes = GeneratedColumn<int>(
      'duration_minutes', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _sessionIdMeta =
      const VerificationMeta('sessionId');
  @override
  late final GeneratedColumn<String> sessionId = GeneratedColumn<String>(
      'session_id', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _homeBatStartSocMeta =
      const VerificationMeta('homeBatStartSoc');
  @override
  late final GeneratedColumn<double> homeBatStartSoc = GeneratedColumn<double>(
      'home_bat_start_soc', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _homeBatEndSocMeta =
      const VerificationMeta('homeBatEndSoc');
  @override
  late final GeneratedColumn<double> homeBatEndSoc = GeneratedColumn<double>(
      'home_bat_end_soc', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _batteryRatingMeta =
      const VerificationMeta('batteryRating');
  @override
  late final GeneratedColumn<String> batteryRating = GeneratedColumn<String>(
      'battery_rating', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('unknown'));
  static const VerificationMeta _ratingAttemptsMeta =
      const VerificationMeta('ratingAttempts');
  @override
  late final GeneratedColumn<int> ratingAttempts = GeneratedColumn<int>(
      'rating_attempts', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _syncedToSheetsMeta =
      const VerificationMeta('syncedToSheets');
  @override
  late final GeneratedColumn<bool> syncedToSheets = GeneratedColumn<bool>(
      'synced_to_sheets', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("synced_to_sheets" IN (0, 1))'),
      defaultValue: const Constant(false));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        startTime,
        endTime,
        energyKwh,
        peakPowerKw,
        durationMinutes,
        sessionId,
        homeBatStartSoc,
        homeBatEndSoc,
        batteryRating,
        ratingAttempts,
        syncedToSheets
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'charges';
  @override
  VerificationContext validateIntegrity(Insertable<Charge> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('start_time')) {
      context.handle(_startTimeMeta,
          startTime.isAcceptableOrUnknown(data['start_time']!, _startTimeMeta));
    } else if (isInserting) {
      context.missing(_startTimeMeta);
    }
    if (data.containsKey('end_time')) {
      context.handle(_endTimeMeta,
          endTime.isAcceptableOrUnknown(data['end_time']!, _endTimeMeta));
    } else if (isInserting) {
      context.missing(_endTimeMeta);
    }
    if (data.containsKey('energy_kwh')) {
      context.handle(_energyKwhMeta,
          energyKwh.isAcceptableOrUnknown(data['energy_kwh']!, _energyKwhMeta));
    } else if (isInserting) {
      context.missing(_energyKwhMeta);
    }
    if (data.containsKey('peak_power_kw')) {
      context.handle(
          _peakPowerKwMeta,
          peakPowerKw.isAcceptableOrUnknown(
              data['peak_power_kw']!, _peakPowerKwMeta));
    } else if (isInserting) {
      context.missing(_peakPowerKwMeta);
    }
    if (data.containsKey('duration_minutes')) {
      context.handle(
          _durationMinutesMeta,
          durationMinutes.isAcceptableOrUnknown(
              data['duration_minutes']!, _durationMinutesMeta));
    } else if (isInserting) {
      context.missing(_durationMinutesMeta);
    }
    if (data.containsKey('session_id')) {
      context.handle(_sessionIdMeta,
          sessionId.isAcceptableOrUnknown(data['session_id']!, _sessionIdMeta));
    } else if (isInserting) {
      context.missing(_sessionIdMeta);
    }
    if (data.containsKey('home_bat_start_soc')) {
      context.handle(
          _homeBatStartSocMeta,
          homeBatStartSoc.isAcceptableOrUnknown(
              data['home_bat_start_soc']!, _homeBatStartSocMeta));
    } else if (isInserting) {
      context.missing(_homeBatStartSocMeta);
    }
    if (data.containsKey('home_bat_end_soc')) {
      context.handle(
          _homeBatEndSocMeta,
          homeBatEndSoc.isAcceptableOrUnknown(
              data['home_bat_end_soc']!, _homeBatEndSocMeta));
    } else if (isInserting) {
      context.missing(_homeBatEndSocMeta);
    }
    if (data.containsKey('battery_rating')) {
      context.handle(
          _batteryRatingMeta,
          batteryRating.isAcceptableOrUnknown(
              data['battery_rating']!, _batteryRatingMeta));
    }
    if (data.containsKey('rating_attempts')) {
      context.handle(
          _ratingAttemptsMeta,
          ratingAttempts.isAcceptableOrUnknown(
              data['rating_attempts']!, _ratingAttemptsMeta));
    }
    if (data.containsKey('synced_to_sheets')) {
      context.handle(
          _syncedToSheetsMeta,
          syncedToSheets.isAcceptableOrUnknown(
              data['synced_to_sheets']!, _syncedToSheetsMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Charge map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Charge(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      startTime: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}start_time'])!,
      endTime: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}end_time'])!,
      energyKwh: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}energy_kwh'])!,
      peakPowerKw: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}peak_power_kw'])!,
      durationMinutes: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}duration_minutes'])!,
      sessionId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}session_id'])!,
      homeBatStartSoc: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}home_bat_start_soc'])!,
      homeBatEndSoc: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}home_bat_end_soc'])!,
      batteryRating: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}battery_rating'])!,
      ratingAttempts: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rating_attempts'])!,
      syncedToSheets: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}synced_to_sheets'])!,
    );
  }

  @override
  $ChargesTable createAlias(String alias) {
    return $ChargesTable(attachedDatabase, alias);
  }
}

class Charge extends DataClass implements Insertable<Charge> {
  final int id;
  final DateTime startTime;
  final DateTime endTime;
  final double energyKwh;
  final double peakPowerKw;
  final int durationMinutes;
  final String sessionId;
  final double homeBatStartSoc;
  final double homeBatEndSoc;
  final String batteryRating;
  final int ratingAttempts;
  final bool syncedToSheets;
  const Charge(
      {required this.id,
      required this.startTime,
      required this.endTime,
      required this.energyKwh,
      required this.peakPowerKw,
      required this.durationMinutes,
      required this.sessionId,
      required this.homeBatStartSoc,
      required this.homeBatEndSoc,
      required this.batteryRating,
      required this.ratingAttempts,
      required this.syncedToSheets});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['start_time'] = Variable<DateTime>(startTime);
    map['end_time'] = Variable<DateTime>(endTime);
    map['energy_kwh'] = Variable<double>(energyKwh);
    map['peak_power_kw'] = Variable<double>(peakPowerKw);
    map['duration_minutes'] = Variable<int>(durationMinutes);
    map['session_id'] = Variable<String>(sessionId);
    map['home_bat_start_soc'] = Variable<double>(homeBatStartSoc);
    map['home_bat_end_soc'] = Variable<double>(homeBatEndSoc);
    map['battery_rating'] = Variable<String>(batteryRating);
    map['rating_attempts'] = Variable<int>(ratingAttempts);
    map['synced_to_sheets'] = Variable<bool>(syncedToSheets);
    return map;
  }

  ChargesCompanion toCompanion(bool nullToAbsent) {
    return ChargesCompanion(
      id: Value(id),
      startTime: Value(startTime),
      endTime: Value(endTime),
      energyKwh: Value(energyKwh),
      peakPowerKw: Value(peakPowerKw),
      durationMinutes: Value(durationMinutes),
      sessionId: Value(sessionId),
      homeBatStartSoc: Value(homeBatStartSoc),
      homeBatEndSoc: Value(homeBatEndSoc),
      batteryRating: Value(batteryRating),
      ratingAttempts: Value(ratingAttempts),
      syncedToSheets: Value(syncedToSheets),
    );
  }

  factory Charge.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Charge(
      id: serializer.fromJson<int>(json['id']),
      startTime: serializer.fromJson<DateTime>(json['startTime']),
      endTime: serializer.fromJson<DateTime>(json['endTime']),
      energyKwh: serializer.fromJson<double>(json['energyKwh']),
      peakPowerKw: serializer.fromJson<double>(json['peakPowerKw']),
      durationMinutes: serializer.fromJson<int>(json['durationMinutes']),
      sessionId: serializer.fromJson<String>(json['sessionId']),
      homeBatStartSoc: serializer.fromJson<double>(json['homeBatStartSoc']),
      homeBatEndSoc: serializer.fromJson<double>(json['homeBatEndSoc']),
      batteryRating: serializer.fromJson<String>(json['batteryRating']),
      ratingAttempts: serializer.fromJson<int>(json['ratingAttempts']),
      syncedToSheets: serializer.fromJson<bool>(json['syncedToSheets']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'startTime': serializer.toJson<DateTime>(startTime),
      'endTime': serializer.toJson<DateTime>(endTime),
      'energyKwh': serializer.toJson<double>(energyKwh),
      'peakPowerKw': serializer.toJson<double>(peakPowerKw),
      'durationMinutes': serializer.toJson<int>(durationMinutes),
      'sessionId': serializer.toJson<String>(sessionId),
      'homeBatStartSoc': serializer.toJson<double>(homeBatStartSoc),
      'homeBatEndSoc': serializer.toJson<double>(homeBatEndSoc),
      'batteryRating': serializer.toJson<String>(batteryRating),
      'ratingAttempts': serializer.toJson<int>(ratingAttempts),
      'syncedToSheets': serializer.toJson<bool>(syncedToSheets),
    };
  }

  Charge copyWith(
          {int? id,
          DateTime? startTime,
          DateTime? endTime,
          double? energyKwh,
          double? peakPowerKw,
          int? durationMinutes,
          String? sessionId,
          double? homeBatStartSoc,
          double? homeBatEndSoc,
          String? batteryRating,
          int? ratingAttempts,
          bool? syncedToSheets}) =>
      Charge(
        id: id ?? this.id,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        energyKwh: energyKwh ?? this.energyKwh,
        peakPowerKw: peakPowerKw ?? this.peakPowerKw,
        durationMinutes: durationMinutes ?? this.durationMinutes,
        sessionId: sessionId ?? this.sessionId,
        homeBatStartSoc: homeBatStartSoc ?? this.homeBatStartSoc,
        homeBatEndSoc: homeBatEndSoc ?? this.homeBatEndSoc,
        batteryRating: batteryRating ?? this.batteryRating,
        ratingAttempts: ratingAttempts ?? this.ratingAttempts,
        syncedToSheets: syncedToSheets ?? this.syncedToSheets,
      );
  Charge copyWithCompanion(ChargesCompanion data) {
    return Charge(
      id: data.id.present ? data.id.value : this.id,
      startTime: data.startTime.present ? data.startTime.value : this.startTime,
      endTime: data.endTime.present ? data.endTime.value : this.endTime,
      energyKwh: data.energyKwh.present ? data.energyKwh.value : this.energyKwh,
      peakPowerKw:
          data.peakPowerKw.present ? data.peakPowerKw.value : this.peakPowerKw,
      durationMinutes: data.durationMinutes.present
          ? data.durationMinutes.value
          : this.durationMinutes,
      sessionId: data.sessionId.present ? data.sessionId.value : this.sessionId,
      homeBatStartSoc: data.homeBatStartSoc.present
          ? data.homeBatStartSoc.value
          : this.homeBatStartSoc,
      homeBatEndSoc: data.homeBatEndSoc.present
          ? data.homeBatEndSoc.value
          : this.homeBatEndSoc,
      batteryRating: data.batteryRating.present
          ? data.batteryRating.value
          : this.batteryRating,
      ratingAttempts: data.ratingAttempts.present
          ? data.ratingAttempts.value
          : this.ratingAttempts,
      syncedToSheets: data.syncedToSheets.present
          ? data.syncedToSheets.value
          : this.syncedToSheets,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Charge(')
          ..write('id: $id, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('energyKwh: $energyKwh, ')
          ..write('peakPowerKw: $peakPowerKw, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('sessionId: $sessionId, ')
          ..write('homeBatStartSoc: $homeBatStartSoc, ')
          ..write('homeBatEndSoc: $homeBatEndSoc, ')
          ..write('batteryRating: $batteryRating, ')
          ..write('ratingAttempts: $ratingAttempts, ')
          ..write('syncedToSheets: $syncedToSheets')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      startTime,
      endTime,
      energyKwh,
      peakPowerKw,
      durationMinutes,
      sessionId,
      homeBatStartSoc,
      homeBatEndSoc,
      batteryRating,
      ratingAttempts,
      syncedToSheets);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Charge &&
          other.id == this.id &&
          other.startTime == this.startTime &&
          other.endTime == this.endTime &&
          other.energyKwh == this.energyKwh &&
          other.peakPowerKw == this.peakPowerKw &&
          other.durationMinutes == this.durationMinutes &&
          other.sessionId == this.sessionId &&
          other.homeBatStartSoc == this.homeBatStartSoc &&
          other.homeBatEndSoc == this.homeBatEndSoc &&
          other.batteryRating == this.batteryRating &&
          other.ratingAttempts == this.ratingAttempts &&
          other.syncedToSheets == this.syncedToSheets);
}

class ChargesCompanion extends UpdateCompanion<Charge> {
  final Value<int> id;
  final Value<DateTime> startTime;
  final Value<DateTime> endTime;
  final Value<double> energyKwh;
  final Value<double> peakPowerKw;
  final Value<int> durationMinutes;
  final Value<String> sessionId;
  final Value<double> homeBatStartSoc;
  final Value<double> homeBatEndSoc;
  final Value<String> batteryRating;
  final Value<int> ratingAttempts;
  final Value<bool> syncedToSheets;
  const ChargesCompanion({
    this.id = const Value.absent(),
    this.startTime = const Value.absent(),
    this.endTime = const Value.absent(),
    this.energyKwh = const Value.absent(),
    this.peakPowerKw = const Value.absent(),
    this.durationMinutes = const Value.absent(),
    this.sessionId = const Value.absent(),
    this.homeBatStartSoc = const Value.absent(),
    this.homeBatEndSoc = const Value.absent(),
    this.batteryRating = const Value.absent(),
    this.ratingAttempts = const Value.absent(),
    this.syncedToSheets = const Value.absent(),
  });
  ChargesCompanion.insert({
    this.id = const Value.absent(),
    required DateTime startTime,
    required DateTime endTime,
    required double energyKwh,
    required double peakPowerKw,
    required int durationMinutes,
    required String sessionId,
    required double homeBatStartSoc,
    required double homeBatEndSoc,
    this.batteryRating = const Value.absent(),
    this.ratingAttempts = const Value.absent(),
    this.syncedToSheets = const Value.absent(),
  })  : startTime = Value(startTime),
        endTime = Value(endTime),
        energyKwh = Value(energyKwh),
        peakPowerKw = Value(peakPowerKw),
        durationMinutes = Value(durationMinutes),
        sessionId = Value(sessionId),
        homeBatStartSoc = Value(homeBatStartSoc),
        homeBatEndSoc = Value(homeBatEndSoc);
  static Insertable<Charge> custom({
    Expression<int>? id,
    Expression<DateTime>? startTime,
    Expression<DateTime>? endTime,
    Expression<double>? energyKwh,
    Expression<double>? peakPowerKw,
    Expression<int>? durationMinutes,
    Expression<String>? sessionId,
    Expression<double>? homeBatStartSoc,
    Expression<double>? homeBatEndSoc,
    Expression<String>? batteryRating,
    Expression<int>? ratingAttempts,
    Expression<bool>? syncedToSheets,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (startTime != null) 'start_time': startTime,
      if (endTime != null) 'end_time': endTime,
      if (energyKwh != null) 'energy_kwh': energyKwh,
      if (peakPowerKw != null) 'peak_power_kw': peakPowerKw,
      if (durationMinutes != null) 'duration_minutes': durationMinutes,
      if (sessionId != null) 'session_id': sessionId,
      if (homeBatStartSoc != null) 'home_bat_start_soc': homeBatStartSoc,
      if (homeBatEndSoc != null) 'home_bat_end_soc': homeBatEndSoc,
      if (batteryRating != null) 'battery_rating': batteryRating,
      if (ratingAttempts != null) 'rating_attempts': ratingAttempts,
      if (syncedToSheets != null) 'synced_to_sheets': syncedToSheets,
    });
  }

  ChargesCompanion copyWith(
      {Value<int>? id,
      Value<DateTime>? startTime,
      Value<DateTime>? endTime,
      Value<double>? energyKwh,
      Value<double>? peakPowerKw,
      Value<int>? durationMinutes,
      Value<String>? sessionId,
      Value<double>? homeBatStartSoc,
      Value<double>? homeBatEndSoc,
      Value<String>? batteryRating,
      Value<int>? ratingAttempts,
      Value<bool>? syncedToSheets}) {
    return ChargesCompanion(
      id: id ?? this.id,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      energyKwh: energyKwh ?? this.energyKwh,
      peakPowerKw: peakPowerKw ?? this.peakPowerKw,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      sessionId: sessionId ?? this.sessionId,
      homeBatStartSoc: homeBatStartSoc ?? this.homeBatStartSoc,
      homeBatEndSoc: homeBatEndSoc ?? this.homeBatEndSoc,
      batteryRating: batteryRating ?? this.batteryRating,
      ratingAttempts: ratingAttempts ?? this.ratingAttempts,
      syncedToSheets: syncedToSheets ?? this.syncedToSheets,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (startTime.present) {
      map['start_time'] = Variable<DateTime>(startTime.value);
    }
    if (endTime.present) {
      map['end_time'] = Variable<DateTime>(endTime.value);
    }
    if (energyKwh.present) {
      map['energy_kwh'] = Variable<double>(energyKwh.value);
    }
    if (peakPowerKw.present) {
      map['peak_power_kw'] = Variable<double>(peakPowerKw.value);
    }
    if (durationMinutes.present) {
      map['duration_minutes'] = Variable<int>(durationMinutes.value);
    }
    if (sessionId.present) {
      map['session_id'] = Variable<String>(sessionId.value);
    }
    if (homeBatStartSoc.present) {
      map['home_bat_start_soc'] = Variable<double>(homeBatStartSoc.value);
    }
    if (homeBatEndSoc.present) {
      map['home_bat_end_soc'] = Variable<double>(homeBatEndSoc.value);
    }
    if (batteryRating.present) {
      map['battery_rating'] = Variable<String>(batteryRating.value);
    }
    if (ratingAttempts.present) {
      map['rating_attempts'] = Variable<int>(ratingAttempts.value);
    }
    if (syncedToSheets.present) {
      map['synced_to_sheets'] = Variable<bool>(syncedToSheets.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ChargesCompanion(')
          ..write('id: $id, ')
          ..write('startTime: $startTime, ')
          ..write('endTime: $endTime, ')
          ..write('energyKwh: $energyKwh, ')
          ..write('peakPowerKw: $peakPowerKw, ')
          ..write('durationMinutes: $durationMinutes, ')
          ..write('sessionId: $sessionId, ')
          ..write('homeBatStartSoc: $homeBatStartSoc, ')
          ..write('homeBatEndSoc: $homeBatEndSoc, ')
          ..write('batteryRating: $batteryRating, ')
          ..write('ratingAttempts: $ratingAttempts, ')
          ..write('syncedToSheets: $syncedToSheets')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ChargesTable charges = $ChargesTable(this);
  late final Index chargesStartTime = Index('charges_start_time',
      'CREATE UNIQUE INDEX charges_start_time ON charges (start_time)');
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities =>
      [charges, chargesStartTime];
}

typedef $$ChargesTableCreateCompanionBuilder = ChargesCompanion Function({
  Value<int> id,
  required DateTime startTime,
  required DateTime endTime,
  required double energyKwh,
  required double peakPowerKw,
  required int durationMinutes,
  required String sessionId,
  required double homeBatStartSoc,
  required double homeBatEndSoc,
  Value<String> batteryRating,
  Value<int> ratingAttempts,
  Value<bool> syncedToSheets,
});
typedef $$ChargesTableUpdateCompanionBuilder = ChargesCompanion Function({
  Value<int> id,
  Value<DateTime> startTime,
  Value<DateTime> endTime,
  Value<double> energyKwh,
  Value<double> peakPowerKw,
  Value<int> durationMinutes,
  Value<String> sessionId,
  Value<double> homeBatStartSoc,
  Value<double> homeBatEndSoc,
  Value<String> batteryRating,
  Value<int> ratingAttempts,
  Value<bool> syncedToSheets,
});

class $$ChargesTableFilterComposer
    extends Composer<_$AppDatabase, $ChargesTable> {
  $$ChargesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get energyKwh => $composableBuilder(
      column: $table.energyKwh, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get peakPowerKw => $composableBuilder(
      column: $table.peakPowerKw, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get homeBatStartSoc => $composableBuilder(
      column: $table.homeBatStartSoc,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get homeBatEndSoc => $composableBuilder(
      column: $table.homeBatEndSoc, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get batteryRating => $composableBuilder(
      column: $table.batteryRating, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get ratingAttempts => $composableBuilder(
      column: $table.ratingAttempts,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get syncedToSheets => $composableBuilder(
      column: $table.syncedToSheets,
      builder: (column) => ColumnFilters(column));
}

class $$ChargesTableOrderingComposer
    extends Composer<_$AppDatabase, $ChargesTable> {
  $$ChargesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startTime => $composableBuilder(
      column: $table.startTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endTime => $composableBuilder(
      column: $table.endTime, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get energyKwh => $composableBuilder(
      column: $table.energyKwh, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get peakPowerKw => $composableBuilder(
      column: $table.peakPowerKw, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get sessionId => $composableBuilder(
      column: $table.sessionId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get homeBatStartSoc => $composableBuilder(
      column: $table.homeBatStartSoc,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get homeBatEndSoc => $composableBuilder(
      column: $table.homeBatEndSoc,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get batteryRating => $composableBuilder(
      column: $table.batteryRating,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get ratingAttempts => $composableBuilder(
      column: $table.ratingAttempts,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get syncedToSheets => $composableBuilder(
      column: $table.syncedToSheets,
      builder: (column) => ColumnOrderings(column));
}

class $$ChargesTableAnnotationComposer
    extends Composer<_$AppDatabase, $ChargesTable> {
  $$ChargesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get startTime =>
      $composableBuilder(column: $table.startTime, builder: (column) => column);

  GeneratedColumn<DateTime> get endTime =>
      $composableBuilder(column: $table.endTime, builder: (column) => column);

  GeneratedColumn<double> get energyKwh =>
      $composableBuilder(column: $table.energyKwh, builder: (column) => column);

  GeneratedColumn<double> get peakPowerKw => $composableBuilder(
      column: $table.peakPowerKw, builder: (column) => column);

  GeneratedColumn<int> get durationMinutes => $composableBuilder(
      column: $table.durationMinutes, builder: (column) => column);

  GeneratedColumn<String> get sessionId =>
      $composableBuilder(column: $table.sessionId, builder: (column) => column);

  GeneratedColumn<double> get homeBatStartSoc => $composableBuilder(
      column: $table.homeBatStartSoc, builder: (column) => column);

  GeneratedColumn<double> get homeBatEndSoc => $composableBuilder(
      column: $table.homeBatEndSoc, builder: (column) => column);

  GeneratedColumn<String> get batteryRating => $composableBuilder(
      column: $table.batteryRating, builder: (column) => column);

  GeneratedColumn<int> get ratingAttempts => $composableBuilder(
      column: $table.ratingAttempts, builder: (column) => column);

  GeneratedColumn<bool> get syncedToSheets => $composableBuilder(
      column: $table.syncedToSheets, builder: (column) => column);
}

class $$ChargesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $ChargesTable,
    Charge,
    $$ChargesTableFilterComposer,
    $$ChargesTableOrderingComposer,
    $$ChargesTableAnnotationComposer,
    $$ChargesTableCreateCompanionBuilder,
    $$ChargesTableUpdateCompanionBuilder,
    (Charge, BaseReferences<_$AppDatabase, $ChargesTable, Charge>),
    Charge,
    PrefetchHooks Function()> {
  $$ChargesTableTableManager(_$AppDatabase db, $ChargesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ChargesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ChargesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ChargesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<DateTime> startTime = const Value.absent(),
            Value<DateTime> endTime = const Value.absent(),
            Value<double> energyKwh = const Value.absent(),
            Value<double> peakPowerKw = const Value.absent(),
            Value<int> durationMinutes = const Value.absent(),
            Value<String> sessionId = const Value.absent(),
            Value<double> homeBatStartSoc = const Value.absent(),
            Value<double> homeBatEndSoc = const Value.absent(),
            Value<String> batteryRating = const Value.absent(),
            Value<int> ratingAttempts = const Value.absent(),
            Value<bool> syncedToSheets = const Value.absent(),
          }) =>
              ChargesCompanion(
            id: id,
            startTime: startTime,
            endTime: endTime,
            energyKwh: energyKwh,
            peakPowerKw: peakPowerKw,
            durationMinutes: durationMinutes,
            sessionId: sessionId,
            homeBatStartSoc: homeBatStartSoc,
            homeBatEndSoc: homeBatEndSoc,
            batteryRating: batteryRating,
            ratingAttempts: ratingAttempts,
            syncedToSheets: syncedToSheets,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required DateTime startTime,
            required DateTime endTime,
            required double energyKwh,
            required double peakPowerKw,
            required int durationMinutes,
            required String sessionId,
            required double homeBatStartSoc,
            required double homeBatEndSoc,
            Value<String> batteryRating = const Value.absent(),
            Value<int> ratingAttempts = const Value.absent(),
            Value<bool> syncedToSheets = const Value.absent(),
          }) =>
              ChargesCompanion.insert(
            id: id,
            startTime: startTime,
            endTime: endTime,
            energyKwh: energyKwh,
            peakPowerKw: peakPowerKw,
            durationMinutes: durationMinutes,
            sessionId: sessionId,
            homeBatStartSoc: homeBatStartSoc,
            homeBatEndSoc: homeBatEndSoc,
            batteryRating: batteryRating,
            ratingAttempts: ratingAttempts,
            syncedToSheets: syncedToSheets,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable<$ChargesTable, Charge>(table),
                    BaseReferences<_$AppDatabase, $ChargesTable, Charge>(
                        db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$ChargesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $ChargesTable,
    Charge,
    $$ChargesTableFilterComposer,
    $$ChargesTableOrderingComposer,
    $$ChargesTableAnnotationComposer,
    $$ChargesTableCreateCompanionBuilder,
    $$ChargesTableUpdateCompanionBuilder,
    (Charge, BaseReferences<_$AppDatabase, $ChargesTable, Charge>),
    Charge,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ChargesTableTableManager get charges =>
      $$ChargesTableTableManager(_db, _db.charges);
}
