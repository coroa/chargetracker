// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'charge_dao.dart';

// ignore_for_file: type=lint
mixin _$ChargeDaoMixin on DatabaseAccessor<AppDatabase> {
  $ChargesTable get charges => attachedDatabase.charges;
  ChargeDaoManager get managers => ChargeDaoManager(this);
}

class ChargeDaoManager {
  final _$ChargeDaoMixin _db;
  ChargeDaoManager(this._db);
  $$ChargesTableTableManager get charges =>
      $$ChargesTableTableManager(_db.attachedDatabase, _db.charges);
}
