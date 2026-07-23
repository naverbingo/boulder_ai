import 'dart:convert';
import 'dart:developer' as developer;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models/simulation_beta.dart';
import 'simulation_state.dart';

abstract class ISimulationBetaRepository {
  Future<List<SimulationBetaModel>> getBetasByRouteId(String routeId);
  Future<SimulationBetaModel?> getBetaById(String id);
  Future<void> saveBeta(SimulationBetaModel beta);
  Future<void> updateBeta(SimulationBetaModel beta);
  Future<void> deleteBeta(String id);
}

typedef SimulationBetaRepository = ISimulationBetaRepository;

class SQLiteSimulationBetaRepository implements ISimulationBetaRepository {
  SQLiteSimulationBetaRepository._();

  static final SQLiteSimulationBetaRepository instance =
      SQLiteSimulationBetaRepository._();

  static const _databaseName = 'boulder_ai.db';
  static const _databaseVersion = 5;
  static const _betasTable = 'simulation_betas';

  Database? _database;

  Future<Database> get _db async {
    final database = _database;
    if (database != null) return database;

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, _databaseName);
    return _database = await openDatabase(
      path,
      version: _databaseVersion,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        await _ensureTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        await _ensureTables(db);
      },
      onOpen: _ensureTables,
    );
  }

  Future<void> _ensureTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_betasTable (
        id TEXT PRIMARY KEY,
        route_id TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT,
        moves_json TEXT NOT NULL,
        total_move_count INTEGER NOT NULL,
        is_completed INTEGER NOT NULL DEFAULT 0,
        start_state_json TEXT,
        end_state_json TEXT,
        body_profile_json TEXT,
        calibration_json TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await _addColumnIfMissing(db, _betasTable, 'end_state_json', 'TEXT');
  }

  @override
  Future<List<SimulationBetaModel>> getBetasByRouteId(String routeId) async {
    final db = await _db;
    final rows = await db.query(
      _betasTable,
      where: 'route_id = ?',
      whereArgs: [routeId],
      orderBy: 'updated_at DESC',
    );
    return rows.map(_betaFromMap).nonNulls.toList();
  }

  @override
  Future<SimulationBetaModel?> getBetaById(String id) async {
    final db = await _db;
    final rows = await db.query(
      _betasTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _betaFromMap(rows.first);
  }

  @override
  Future<void> saveBeta(SimulationBetaModel beta) async {
    final db = await _db;
    await db.insert(
      _betasTable,
      _betaToMap(beta),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> updateBeta(SimulationBetaModel beta) => saveBeta(beta);

  @override
  Future<void> deleteBeta(String id) async {
    final db = await _db;
    await db.delete(_betasTable, where: 'id = ?', whereArgs: [id]);
  }

  Map<String, Object?> _betaToMap(SimulationBetaModel beta) {
    return {
      'id': beta.id,
      'route_id': beta.routeId,
      'name': beta.name,
      'description': beta.description,
      'moves_json': jsonEncode(
        beta.moves.map((move) => move.toJson()).toList(),
      ),
      'total_move_count': beta.totalMoveCount,
      'is_completed': beta.isCompleted ? 1 : 0,
      'start_state_json': _encodeNullable(beta.startStateSnapshot?.toJson()),
      'end_state_json': _encodeNullable(beta.endStateSnapshot?.toJson()),
      'body_profile_json': _encodeNullable(beta.bodyProfileSnapshot?.toJson()),
      'calibration_json': _encodeNullable(beta.calibrationSnapshot?.toJson()),
      'created_at': beta.createdAt.toIso8601String(),
      'updated_at': beta.updatedAt.toIso8601String(),
    };
  }

  SimulationBetaModel? _betaFromMap(Map<String, Object?> map) {
    try {
      final movesData = _decodeList(map['moves_json'] as String?);
      return SimulationBetaModel(
        id: map['id'] as String,
        routeId: map['route_id'] as String,
        name: map['name'] as String,
        description: (map['description'] as String?) ?? '',
        moves: movesData
            .whereType<Map>()
            .map(
              (item) => SimulationMove.fromJson(item.cast<String, Object?>()),
            )
            .toList(),
        totalMoveCount: (map['total_move_count'] as num).toInt(),
        isCompleted: ((map['is_completed'] as num?) ?? 0).toInt() == 1,
        startStateSnapshot: _decodeMap(
          map['start_state_json'] as String?,
        )?.let(SimulationPoseSnapshot.fromJson),
        endStateSnapshot: _decodeMap(
          map['end_state_json'] as String?,
        )?.let(SimulationPoseSnapshot.fromJson),
        bodyProfileSnapshot: _decodeMap(
          map['body_profile_json'] as String?,
        )?.let(BetaBodyProfileSnapshot.fromJson),
        calibrationSnapshot: _decodeMap(
          map['calibration_json'] as String?,
        )?.let(SimulationCalibrationSnapshot.fromJson),
        createdAt: DateTime.parse(map['created_at'] as String),
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
    } catch (error, stackTrace) {
      developer.log(
        'Skipping malformed simulation beta row.',
        name: 'BoulderAI.SimulationBeta',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  String? _encodeNullable(Map<String, Object?>? value) {
    if (value == null) return null;
    return jsonEncode(value);
  }

  Map<String, Object?>? _decodeMap(String? value) {
    if (value == null || value.isEmpty) return null;
    final data = jsonDecode(value);
    if (data is! Map) return null;
    return data.cast<String, Object?>();
  }

  List<Object?> _decodeList(String? value) {
    if (value == null || value.isEmpty) return const [];
    final data = jsonDecode(value);
    return data is List ? data : const [];
  }

  Future<void> _addColumnIfMissing(
    Database db,
    String tableName,
    String columnName,
    String definition,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($tableName)');
    final exists = columns.any((column) => column['name'] == columnName);
    if (exists) return;
    await db.execute(
      'ALTER TABLE $tableName ADD COLUMN $columnName $definition',
    );
  }
}

extension _Let<T> on T {
  R let<R>(R Function(T value) block) => block(this);
}
