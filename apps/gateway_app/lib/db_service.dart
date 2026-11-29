import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import 'platform/sms_api.g.dart';

class SmsRecord {
  final String id;
  final String direction;
  final String address;
  final String body;
  final int? subscriptionId;
  final String status;
  final String? errorName;
  final int? partCount;
  final int createdAt;

  const SmsRecord({
    required this.id,
    required this.direction,
    required this.address,
    required this.body,
    this.subscriptionId,
    required this.status,
    this.errorName,
    this.partCount,
    required this.createdAt,
  });

  factory SmsRecord.fromMap(Map<String, dynamic> m) => SmsRecord(
        id: m['id'] as String,
        direction: m['direction'] as String,
        address: m['address'] as String,
        body: m['body'] as String,
        subscriptionId: m['subscription_id'] as int?,
        status: m['status'] as String,
        errorName: m['error_name'] as String?,
        partCount: m['part_count'] as int?,
        createdAt: m['created_at'] as int,
      );
}

class DbService {
  static const _dbName = 'sms_gateway.db';
  static const _version = 1;
  Database? _db;

  Future<void> init() async {
    final path = join(await getDatabasesPath(), _dbName);
    _db = await openDatabase(
      path,
      version: _version,
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE messages (
            id TEXT PRIMARY KEY,
            direction TEXT NOT NULL,
            address TEXT NOT NULL,
            body TEXT NOT NULL,
            subscription_id INTEGER,
            status TEXT NOT NULL,
            error_name TEXT,
            part_count INTEGER,
            created_at INTEGER NOT NULL
          )
        ''');
      },
    );
  }

  Future<void> insertInbound({
    required String id,
    required String from,
    required String body,
    required int timestampMs,
    required int subscriptionId,
  }) async {
    await _db!.insert('messages', {
      'id': id,
      'direction': 'inbound',
      'address': from,
      'body': body,
      'subscription_id': subscriptionId,
      'status': 'received',
      'created_at': timestampMs,
    });
  }

  Future<void> insertOutbound({
    required String id,
    required String address,
    required String body,
    int? subscriptionId,
    required int partCount,
  }) async {
    await _db!.insert('messages', {
      'id': id,
      'direction': 'outbound',
      'address': address,
      'body': body,
      'subscription_id': subscriptionId,
      'status': 'queued',
      'part_count': partCount,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> updatePartResult({
    required String messageId,
    required int partIndex,
    required SmsResultKind kind,
    required int resultCode,
    String? errorName,
  }) async {
    final success = resultCode == -1; // Activity.RESULT_OK
    final status = switch ((kind, success)) {
      (SmsResultKind.sent, true) => 'sent',
      (SmsResultKind.sent, false) => 'failed',
      (SmsResultKind.delivered, true) => 'delivered',
      (SmsResultKind.delivered, false) => 'failed',
    };
    await _db!.update(
      'messages',
      {
        'status': status,
        if (errorName != null) 'error_name': errorName,
      },
      where: 'id = ?',
      whereArgs: [messageId],
    );
  }

  Future<List<SmsRecord>> queryAll({int limit = 200}) async {
    final rows = await _db!.query(
      'messages',
      orderBy: 'created_at DESC',
      limit: limit,
    );
    return rows.map(SmsRecord.fromMap).toList();
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
