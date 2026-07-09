import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/hold.dart';
import '../models/gym.dart';
import '../models/route_model.dart';
import '../models/wall.dart';
import '../data/seed/seed_gym.dart';
import '../data/seed/seed_wall.dart';

class RouteRepository {
  RouteRepository._();

  static final RouteRepository instance = RouteRepository._();

  static const _databaseName = 'boulder_ai.db';
  static const _databaseVersion = 5;
  static const _gymsTable = 'gyms';
  static const _wallsTable = 'walls';
  static const _routesTable = 'routes';
  static const _holdsTable = 'holds';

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
        await _createGymsTable(db);
        await _createWallsTable(db);
        await db.execute('''
          CREATE TABLE $_routesTable (
            id TEXT PRIMARY KEY,
            gym_id TEXT,
            wall_id TEXT,
            name TEXT NOT NULL,
            gym TEXT NOT NULL,
            grade TEXT NOT NULL,
            description TEXT NOT NULL,
            image_path TEXT NOT NULL,
            route_color TEXT NOT NULL DEFAULT 'orange',
            sector_name TEXT,
            created_at TEXT NOT NULL,
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE $_holdsTable (
            id INTEGER NOT NULL,
            route_id TEXT NOT NULL,
            x REAL NOT NULL,
            y REAL NOT NULL,
            size REAL NOT NULL,
            type TEXT NOT NULL,
            color TEXT NOT NULL,
            hand INTEGER NOT NULL,
            foot INTEGER NOT NULL,
            match INTEGER NOT NULL,
            sort_order INTEGER NOT NULL,
            PRIMARY KEY (route_id, id),
            FOREIGN KEY (route_id) REFERENCES $_routesTable (id)
              ON DELETE CASCADE
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _addColumnIfMissing(
            db,
            _routesTable,
            'description',
            "TEXT NOT NULL DEFAULT ''",
          );
          await _addColumnIfMissing(db, _routesTable, 'updated_at', 'TEXT');
          await db.execute(
            'UPDATE $_routesTable SET updated_at = created_at WHERE updated_at IS NULL',
          );
        }
        if (oldVersion < 3) {
          await _addColumnIfMissing(
            db,
            _routesTable,
            'route_color',
            "TEXT NOT NULL DEFAULT 'orange'",
          );
        }
        if (oldVersion < 4) {
          await _createGymsTable(db);
          await _createWallsTable(db);
          await _addColumnIfMissing(db, _routesTable, 'gym_id', 'TEXT');
          await _addColumnIfMissing(db, _routesTable, 'wall_id', 'TEXT');
          await _addColumnIfMissing(db, _routesTable, 'sector_name', 'TEXT');
        }
        if (oldVersion < 5) {
          await _createWallsTable(db);
          await _addColumnIfMissing(
            db,
            _wallsTable,
            'image_path',
            "TEXT NOT NULL DEFAULT ''",
          );
        }
        await _ensureRouteMigrationColumns(db);
        await _ensureWallMigrationColumns(db);
      },
    );
  }

  static Future<void> _ensureRouteMigrationColumns(Database db) async {
    await _addColumnIfMissing(
      db,
      _routesTable,
      'description',
      "TEXT NOT NULL DEFAULT ''",
    );
    await _addColumnIfMissing(db, _routesTable, 'updated_at', 'TEXT');
    await _addColumnIfMissing(
      db,
      _routesTable,
      'route_color',
      "TEXT NOT NULL DEFAULT 'orange'",
    );
    await _addColumnIfMissing(
      db,
      _routesTable,
      'image_path',
      "TEXT NOT NULL DEFAULT ''",
    );
    await _addColumnIfMissing(db, _routesTable, 'gym_id', 'TEXT');
    await _addColumnIfMissing(db, _routesTable, 'wall_id', 'TEXT');
    await _addColumnIfMissing(db, _routesTable, 'sector_name', 'TEXT');
    await db.execute(
      'UPDATE $_routesTable SET updated_at = created_at WHERE updated_at IS NULL',
    );
  }

  static Future<void> _ensureWallMigrationColumns(Database db) async {
    await _createWallsTable(db);
    await _addColumnIfMissing(
      db,
      _wallsTable,
      'image_path',
      "TEXT NOT NULL DEFAULT ''",
    );
  }

  static Future<bool> _hasColumn(
    Database db,
    String tableName,
    String columnName,
  ) async {
    final columns = await db.rawQuery('PRAGMA table_info($tableName)');
    return columns.any((column) => column['name'] == columnName);
  }

  static Future<void> _addColumnIfMissing(
    Database db,
    String tableName,
    String columnName,
    String definition,
  ) async {
    if (await _hasColumn(db, tableName, columnName)) return;
    await db.execute(
      'ALTER TABLE $tableName ADD COLUMN $columnName $definition',
    );
  }

  static Future<void> _createGymsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_gymsTable (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        address TEXT NOT NULL,
        memo TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _createWallsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_wallsTable (
        id TEXT PRIMARY KEY,
        gym_id TEXT NOT NULL,
        name TEXT NOT NULL,
        sector_name TEXT NOT NULL,
        image_path TEXT NOT NULL DEFAULT '',
        memo TEXT NOT NULL,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> saveGym(GymModel gym) async {
    final db = await _db;
    await db.insert(
      _gymsTable,
      gym.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<GymModel>> getGyms() async {
    final db = await _db;
    final rows = await db.query(_gymsTable, orderBy: 'updated_at DESC');
    final localGyms = rows.map(GymModel.fromMap).toList();
    return _mergeGyms(SeedGymData.gyms, localGyms);
  }

  Future<void> deleteGym(String id, {required bool cascade}) async {
    final db = await _db;
    await db.transaction((txn) async {
      if (cascade) {
        await txn.delete(_routesTable, where: 'gym_id = ?', whereArgs: [id]);
        await txn.delete(_wallsTable, where: 'gym_id = ?', whereArgs: [id]);
      }
      await txn.delete(_gymsTable, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> countWallsForGym(String gymId) async {
    final db = await _db;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $_wallsTable WHERE gym_id = ?',
            [gymId],
          ),
        ) ??
        0;
  }

  Future<int> countRoutesForGym(String gymId) async {
    final db = await _db;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $_routesTable WHERE gym_id = ?',
            [gymId],
          ),
        ) ??
        0;
  }

  Future<void> saveWall(WallModel wall) async {
    final db = await _db;
    await db.insert(
      _wallsTable,
      wall.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<WallModel>> getWalls({String? gymId}) async {
    final db = await _db;
    final rows = await db.query(
      _wallsTable,
      where: gymId == null ? null : 'gym_id = ?',
      whereArgs: gymId == null ? null : [gymId],
      orderBy: 'updated_at DESC',
    );
    final localWalls = rows.map(WallModel.fromMap).toList();
    final seedWalls = SeedWallData.walls
        .where((wall) => gymId == null || wall.gymId == gymId)
        .toList();
    return _mergeWalls(seedWalls, localWalls);
  }

  Future<void> deleteWall(String id, {required bool cascade}) async {
    final db = await _db;
    await db.transaction((txn) async {
      if (cascade) {
        await txn.delete(_routesTable, where: 'wall_id = ?', whereArgs: [id]);
      }
      await txn.delete(_wallsTable, where: 'id = ?', whereArgs: [id]);
    });
  }

  Future<int> countRoutesForWall(String wallId) async {
    final db = await _db;
    return Sqflite.firstIntValue(
          await db.rawQuery(
            'SELECT COUNT(*) FROM $_routesTable WHERE wall_id = ?',
            [wallId],
          ),
        ) ??
        0;
  }

  Future<void> saveRoute(RouteModel route) async {
    final db = await _db;

    await db.transaction((txn) async {
      await txn.insert(
        _routesTable,
        route.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await txn.delete(
        _holdsTable,
        where: 'route_id = ?',
        whereArgs: [route.id],
      );

      for (final entry in route.holds.asMap().entries) {
        await txn.insert(
          _holdsTable,
          entry.value.toMap(route.id, entry.key),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> updateRoute(RouteModel route) async {
    await saveRoute(route);
  }

  Future<List<RouteModel>> getRoutes() async {
    final db = await _db;

    final routeRows = await db.query(_routesTable, orderBy: 'updated_at DESC');

    final routes = <RouteModel>[];
    for (final routeRow in routeRows) {
      final holds = await _getHolds(db, routeRow['id'] as String);
      routes.add(RouteModel.fromMap(routeRow, holds));
    }

    return routes;
  }

  Future<void> deleteRoute(String id) async {
    final db = await _db;
    await db.delete(_routesTable, where: 'id = ?', whereArgs: [id]);
  }

  Future<List<HoldPoint>> _getHolds(Database db, String routeId) async {
    final holdRows = await db.query(
      _holdsTable,
      where: 'route_id = ?',
      whereArgs: [routeId],
      orderBy: 'sort_order ASC',
    );

    return holdRows.map(HoldPoint.fromMap).toList();
  }

  List<GymModel> _mergeGyms(List<GymModel> seed, List<GymModel> local) {
    final localIds = local.map((gym) => gym.id).toSet();
    return [...seed.where((gym) => !localIds.contains(gym.id)), ...local];
  }

  List<WallModel> _mergeWalls(List<WallModel> seed, List<WallModel> local) {
    final localIds = local.map((wall) => wall.id).toSet();
    return [...seed.where((wall) => !localIds.contains(wall.id)), ...local];
  }
}
