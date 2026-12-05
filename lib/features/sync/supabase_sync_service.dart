import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../core/database/app_database.dart';

class SyncReport {
  const SyncReport({
    required this.pushedRows,
    required this.pulledRows,
    required this.syncedAt,
  });

  final int pushedRows;
  final int pulledRows;
  final DateTime syncedAt;
}

class SyncAuthSession {
  const SyncAuthSession({
    required this.accessToken,
    required this.userId,
    this.refreshToken,
    this.email,
  });

  final String accessToken;
  final String userId;
  final String? refreshToken;
  final String? email;
}

class SyncAuthExpiredException implements Exception {
  const SyncAuthExpiredException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SupabaseSyncService {
  SupabaseSyncService(this._appDb, {http.Client? client})
    : _client = client ?? http.Client();

  static const _requestTimeout = Duration(seconds: 20);

  final AppDatabase _appDb;
  final http.Client _client;
  final Map<String, Set<String>> _tableColumnsCache = {};

  Future<SyncAuthSession> signIn({
    required String supabaseUrl,
    required String anonKey,
    required String email,
    required String password,
  }) async {
    final base = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final res = await _client
        .post(
          Uri.parse('$base/auth/v1/token?grant_type=password'),
          headers: {
            'Content-Type': 'application/json',
            'apikey': anonKey.trim(),
          },
          body: jsonEncode({
            'email': email.trim(),
            'password': password,
          }),
        )
        .timeout(_requestTimeout);

    if (res.statusCode >= 400) {
      throw Exception('Login Supabase gagal (${res.statusCode}).');
    }
    return _parseAuthSession(res.body, fallbackEmail: email.trim());
  }

  Future<SyncAuthSession> refreshSession({
    required String supabaseUrl,
    required String anonKey,
    required String refreshToken,
  }) async {
    final base = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanRefresh = refreshToken.trim();
    if (cleanRefresh.isEmpty) {
      throw Exception('Sesi Supabase tidak tersedia.');
    }

    final res = await _client
        .post(
          Uri.parse('$base/auth/v1/token?grant_type=refresh_token'),
          headers: {
            'Content-Type': 'application/json',
            'apikey': anonKey.trim(),
          },
          body: jsonEncode({'refresh_token': cleanRefresh}),
        )
        .timeout(_requestTimeout);

    if (res.statusCode == 400 ||
        res.statusCode == 401 ||
        res.statusCode == 403) {
      throw SyncAuthExpiredException(
        'Sesi Supabase berakhir (${res.statusCode}).',
      );
    }
    if (res.statusCode >= 500) {
      throw Exception('Server Supabase bermasalah (${res.statusCode}).');
    }
    if (res.statusCode >= 400) {
      throw Exception('Refresh sesi gagal (${res.statusCode}).');
    }
    return _parseAuthSession(res.body, fallbackRefreshToken: cleanRefresh);
  }

  SyncAuthSession _parseAuthSession(
    String rawBody, {
    String? fallbackRefreshToken,
    String? fallbackEmail,
  }) {
    final data = jsonDecode(rawBody);
    if (data is! Map<String, dynamic>) {
      throw Exception('Respons auth Supabase tidak valid.');
    }
    final token = (data['access_token'] ?? '').toString();
    final user = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final userId = (user['id'] ?? '').toString();
    if (token.isEmpty || userId.isEmpty) {
      throw Exception('Token atau user ID Supabase kosong.');
    }
    final nextRefresh = (data['refresh_token'] ?? fallbackRefreshToken ?? '')
        .toString();
    final email = (user['email'] ?? fallbackEmail ?? '').toString();
    return SyncAuthSession(
      accessToken: token,
      userId: userId,
      refreshToken: nextRefresh.isEmpty ? null : nextRefresh,
      email: email.isEmpty ? null : email,
    );
  }

  Future<SyncReport> syncAll({
    required String supabaseUrl,
    required String anonKey,
    required SyncAuthSession session,
    String? lastSyncedAtIso,
  }) async {
    final base = supabaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    int pushed = 0;
    int pulled = 0;
    DateTime? maxRemoteUpdatedAt;
    DateTime? lastServerDate;

    void trackResDate(http.Response res) {
      final rawDate = res.headers['date'];
      if (rawDate == null || rawDate.trim().isEmpty) return;
      try {
        final parsed = HttpDate.parse(rawDate.trim()).toUtc();
        if (lastServerDate == null || parsed.isAfter(lastServerDate!)) {
          lastServerDate = parsed;
        }
      } catch (_) {}
    }

    void trackRemoteUpdatedAt(dynamic rawUpdated) {
      final parsed = DateTime.tryParse('${rawUpdated ?? ''}')?.toUtc();
      if (parsed == null) return;
      if (maxRemoteUpdatedAt == null || parsed.isAfter(maxRemoteUpdatedAt!)) {
        maxRemoteUpdatedAt = parsed;
      }
    }

    // 1. Push pending local records in FK-safe order (0 bytes photo)
    pushed += await _pushProfile(
      base: base,
      anonKey: anonKey,
      session: session,
      onResponse: trackResDate,
    );
    pushed += await _pushWeightLogs(
      base: base,
      anonKey: anonKey,
      session: session,
      onResponse: trackResDate,
    );
    pushed += await _pushTable(
      base: base,
      anonKey: anonKey,
      session: session,
      table: 'packaged_products',
      pkColumn: 'barcode',
      onConflict: 'user_id,barcode',
      onResponse: trackResDate,
    );
    pushed += await _pushTable(
      base: base,
      anonKey: anonKey,
      session: session,
      table: 'meals',
      pkColumn: 'id',
      stripColumns: const {'local_image_path'},
      onResponse: trackResDate,
    );
    pushed += await _pushTable(
      base: base,
      anonKey: anonKey,
      session: session,
      table: 'meal_items',
      pkColumn: 'id',
      onResponse: trackResDate,
    );
    pushed += await _pushTable(
      base: base,
      anonKey: anonKey,
      session: session,
      table: 'meal_item_micronutrients',
      pkColumn: 'meal_item_id',
      onResponse: trackResDate,
    );
    pushed += await _pushTable(
      base: base,
      anonKey: anonKey,
      session: session,
      table: 'favorite_meals',
      pkColumn: 'id',
      onResponse: trackResDate,
    );
    pushed += await _pushTable(
      base: base,
      anonKey: anonKey,
      session: session,
      table: 'favorite_meal_items',
      pkColumn: 'id',
      onResponse: trackResDate,
    );

    // 2. Pull profile & delta updates from Supabase
    pulled += await _pullProfile(
      base: base,
      anonKey: anonKey,
      session: session,
      onResponse: trackResDate,
      onRemoteUpdatedAt: trackRemoteUpdatedAt,
    );

    final pullTables = [
      ('weight_logs', 'id'),
      ('packaged_products', 'barcode'),
      ('meals', 'id'),
      ('meal_items', 'id'),
      ('meal_item_micronutrients', 'meal_item_id'),
      ('favorite_meals', 'id'),
      ('favorite_meal_items', 'id'),
    ];
    for (final (table, pk) in pullTables) {
      pulled += await _pullTableDelta(
        base: base,
        anonKey: anonKey,
        session: session,
        table: table,
        pkColumn: pk,
        sinceIso: lastSyncedAtIso,
        onResponse: trackResDate,
        onRemoteUpdatedAt: trackRemoteUpdatedAt,
      );
    }

    final syncedAt = maxRemoteUpdatedAt ??
        (lastServerDate ?? DateTime.now().toUtc()).subtract(
          const Duration(seconds: 5),
        );

    return SyncReport(
      pushedRows: pushed,
      pulledRows: pulled,
      syncedAt: syncedAt,
    );
  }

  Map<String, String> _headers(String anonKey, SyncAuthSession session) => {
    'Content-Type': 'application/json',
    'apikey': anonKey.trim(),
    'Authorization': 'Bearer ${session.accessToken}',
  };

  Future<Set<String>> _getLocalColumns(String table) async {
    final cached = _tableColumnsCache[table];
    if (cached != null) return cached;
    final info = await _appDb.db.rawQuery('PRAGMA table_info($table)');
    final cols = info
        .map((r) => '${r['name'] ?? ''}')
        .where((c) => c.isNotEmpty)
        .toSet();
    _tableColumnsCache[table] = cols;
    return cols;
  }

  Future<void> _upsertSqliteRow(
    dynamic executor,
    String table,
    Map<String, Object?> values,
    String pkColumn,
  ) async {
    final cols = values.keys.toList();
    final placeholders = List.filled(cols.length, '?').join(', ');
    final updates = cols
        .where((c) => c != pkColumn)
        .map((c) => '$c = excluded.$c')
        .join(', ');
    final sql =
        'INSERT INTO $table (${cols.join(', ')}) VALUES ($placeholders) '
        'ON CONFLICT($pkColumn) DO UPDATE SET $updates';
    await executor.rawInsert(sql, cols.map((c) => values[c]).toList());
  }

  Future<int> _pushProfile({
    required String base,
    required String anonKey,
    required SyncAuthSession session,
    required void Function(http.Response) onResponse,
  }) async {
    final rows = await _appDb.db.query(
      'profiles',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
      limit: 1,
    );
    if (rows.isEmpty) return 0;

    final row = rows.first;
    final localId = row['id'] as String;
    final payload = Map<String, dynamic>.from(row)
      ..remove('sync_status')
      ..['id'] = session.userId;

    final res = await _client
        .post(
          Uri.parse('$base/rest/v1/profiles?on_conflict=id'),
          headers: {
            ..._headers(anonKey, session),
            'Prefer': 'resolution=merge-duplicates,return=minimal',
          },
          body: jsonEncode([payload]),
        )
        .timeout(_requestTimeout);
    onResponse(res);
    if (res.statusCode >= 400) {
      throw Exception('Push profiles gagal (${res.statusCode}): ${res.body}');
    }

    await _appDb.db.update(
      'profiles',
      {'id': session.userId, 'sync_status': 'synced'},
      where: 'id = ?',
      whereArgs: [localId],
    );
    return 1;
  }

  Future<int> _pushWeightLogs({
    required String base,
    required String anonKey,
    required SyncAuthSession session,
    required void Function(http.Response) onResponse,
  }) async {
    final rows = await _appDb.db.query(
      'weight_logs',
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
    if (rows.isEmpty) return 0;

    final mutableRows = rows.map((r) => Map<String, Object?>.from(r)).toList();
    final activeDates = mutableRows
        .where((r) => r['deleted_at'] == null && r['logged_date'] != null)
        .map((r) => '${r['logged_date']}')
        .toSet()
        .toList();

    if (activeDates.isNotEmpty) {
      final uri = Uri.parse(
        '$base/rest/v1/weight_logs'
        '?logged_date=in.(${activeDates.join(',')})'
        '&deleted_at=is.null&select=id,logged_date',
      );
      final lookupRes = await _client
          .get(uri, headers: _headers(anonKey, session))
          .timeout(_requestTimeout);
      onResponse(lookupRes);
      if (lookupRes.statusCode >= 400) {
        throw Exception(
          'Cek weight_logs remote gagal (${lookupRes.statusCode}): ${lookupRes.body}',
        );
      }
      final remoteList = jsonDecode(lookupRes.body) as List<dynamic>;
      final dateToRemoteId = <String, String>{};
      for (final raw in remoteList) {
        if (raw is! Map) continue;
        final d = '${raw['logged_date'] ?? ''}';
        final id = '${raw['id'] ?? ''}';
        if (d.isNotEmpty && id.isNotEmpty) {
          dateToRemoteId[d] = id;
        }
      }

      for (final row in mutableRows) {
        if (row['deleted_at'] != null) continue;
        final date = '${row['logged_date'] ?? ''}';
        final localId = '${row['id'] ?? ''}';
        final remoteId = dateToRemoteId[date];
        if (remoteId != null && remoteId != localId) {
          final existingRemote = await _appDb.db.query(
            'weight_logs',
            columns: ['id'],
            where: 'id = ?',
            whereArgs: [remoteId],
            limit: 1,
          );
          if (existingRemote.isEmpty) {
            await _appDb.db.update(
              'weight_logs',
              {'id': remoteId},
              where: 'id = ?',
              whereArgs: [localId],
            );
          } else {
            await _appDb.db.transaction((txn) async {
              await txn.delete(
                'weight_logs',
                where: 'id = ?',
                whereArgs: [localId],
              );
              await txn.update(
                'weight_logs',
                {
                  'logged_date': row['logged_date'],
                  'weight_kg': row['weight_kg'],
                  'body_fat_pct': row['body_fat_pct'],
                  'note': row['note'],
                  'updated_at': row['updated_at'],
                  'deleted_at': null,
                  'sync_status': 'pending',
                },
                where: 'id = ?',
                whereArgs: [remoteId],
              );
            });
          }
          row['id'] = remoteId;
        }
      }
    }

    final payload = mutableRows
        .map(
          (r) => Map<String, dynamic>.from(r)
            ..remove('sync_status')
            ..['user_id'] = session.userId,
        )
        .toList();

    final res = await _client
        .post(
          Uri.parse('$base/rest/v1/weight_logs?on_conflict=id'),
          headers: {
            ..._headers(anonKey, session),
            'Prefer': 'resolution=merge-duplicates,return=minimal',
          },
          body: jsonEncode(payload),
        )
        .timeout(_requestTimeout);
    onResponse(res);
    if (res.statusCode >= 400) {
      throw Exception('Push weight_logs gagal (${res.statusCode}): ${res.body}');
    }

    final batch = _appDb.db.batch();
    for (final row in mutableRows) {
      batch.update(
        'weight_logs',
        {'sync_status': 'synced'},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }
    await batch.commit(noResult: true);
    return mutableRows.length;
  }

  Future<int> _pushTable({
    required String base,
    required String anonKey,
    required SyncAuthSession session,
    required String table,
    required String pkColumn,
    String? onConflict,
    Set<String> stripColumns = const {},
    required void Function(http.Response) onResponse,
  }) async {
    final rows = await _appDb.db.query(
      table,
      where: 'sync_status = ?',
      whereArgs: ['pending'],
    );
    if (rows.isEmpty) return 0;

    final payload = rows.map((r) {
      final copy = Map<String, dynamic>.from(r)..remove('sync_status');
      for (final col in stripColumns) {
        copy.remove(col);
      }
      copy['user_id'] = session.userId;
      return copy;
    }).toList();

    final conflictTarget = onConflict ?? pkColumn;
    final res = await _client
        .post(
          Uri.parse('$base/rest/v1/$table?on_conflict=$conflictTarget'),
          headers: {
            ..._headers(anonKey, session),
            'Prefer': 'resolution=merge-duplicates,return=minimal',
          },
          body: jsonEncode(payload),
        )
        .timeout(_requestTimeout);
    onResponse(res);
    if (res.statusCode >= 400) {
      throw Exception('Push $table gagal (${res.statusCode}): ${res.body}');
    }

    final batch = _appDb.db.batch();
    for (final r in rows) {
      batch.update(
        table,
        {'sync_status': 'synced'},
        where: '$pkColumn = ?',
        whereArgs: [r[pkColumn]],
      );
    }
    await batch.commit(noResult: true);
    return rows.length;
  }

  Future<int> _pullProfile({
    required String base,
    required String anonKey,
    required SyncAuthSession session,
    required void Function(http.Response) onResponse,
    required void Function(dynamic) onRemoteUpdatedAt,
  }) async {
    final encodedId = Uri.encodeQueryComponent(session.userId);
    final res = await _client
        .get(
          Uri.parse('$base/rest/v1/profiles?id=eq.$encodedId&limit=1'),
          headers: _headers(anonKey, session),
        )
        .timeout(_requestTimeout);
    onResponse(res);
    if (res.statusCode >= 400) {
      throw Exception('Pull profiles gagal (${res.statusCode}): ${res.body}');
    }

    final list = jsonDecode(res.body) as List<dynamic>;
    if (list.isEmpty) return 0;

    final remote = Map<String, dynamic>.from(list.first as Map);
    onRemoteUpdatedAt(remote['updated_at']);
    final remoteUpdated = DateTime.tryParse(
      '${remote['updated_at'] ?? ''}',
    )?.toUtc();

    final localRows = await _appDb.db.query('profiles', limit: 1);
    if (localRows.isNotEmpty) {
      final localUpdated = DateTime.tryParse(
        '${localRows.first['updated_at'] ?? ''}',
      )?.toUtc();
      if (remoteUpdated != null &&
          localUpdated != null &&
          !remoteUpdated.isAfter(localUpdated)) {
        return 0;
      }
      if (remoteUpdated == null) return 0;
    }

    final validCols = await _getLocalColumns('profiles');
    final clean = <String, Object?>{};
    for (final entry in remote.entries) {
      if (validCols.contains(entry.key) && entry.key != 'sync_status') {
        clean[entry.key] = entry.value;
      }
    }
    clean['id'] = session.userId;
    clean['sync_status'] = 'synced';

    await _appDb.db.transaction((txn) async {
      if (localRows.isNotEmpty && localRows.first['id'] != session.userId) {
        await txn.delete(
          'profiles',
          where: 'id = ?',
          whereArgs: [localRows.first['id']],
        );
      }
      await _upsertSqliteRow(txn, 'profiles', clean, 'id');
    });
    return 1;
  }

  Future<int> _pullTableDelta({
    required String base,
    required String anonKey,
    required SyncAuthSession session,
    required String table,
    required String pkColumn,
    String? sinceIso,
    required void Function(http.Response) onResponse,
    required void Function(dynamic) onRemoteUpdatedAt,
  }) async {
    final filter = sinceIso != null && sinceIso.isNotEmpty
        ? '?updated_at=gte.${Uri.encodeQueryComponent(sinceIso)}&order=updated_at.asc'
        : '?order=updated_at.asc';

    final res = await _client
        .get(
          Uri.parse('$base/rest/v1/$table$filter'),
          headers: _headers(anonKey, session),
        )
        .timeout(_requestTimeout);
    onResponse(res);
    if (res.statusCode >= 400) {
      throw Exception('Pull $table gagal (${res.statusCode}): ${res.body}');
    }

    final list = jsonDecode(res.body) as List<dynamic>;
    if (list.isEmpty) return 0;

    final validCols = await _getLocalColumns(table);

    await _appDb.db.transaction((txn) async {
      for (final item in list) {
        final remote = Map<String, dynamic>.from(item as Map);
        onRemoteUpdatedAt(remote['updated_at']);

        final clean = <String, Object?>{};
        for (final entry in remote.entries) {
          if (!validCols.contains(entry.key)) continue;
          if (entry.key == 'sync_status') continue;
          if (table == 'meals' && entry.key == 'local_image_path') continue;
          clean[entry.key] = entry.value;
        }
        clean['sync_status'] = 'synced';
        await _upsertSqliteRow(txn, table, clean, pkColumn);
      }
    });
    return list.length;
  }
}
