import '../../domain/entities/ptt_channel.dart';
import '../../domain/repositories/ptt_repository.dart';
import '../datasources/local/app_database.dart';

class PttRepositoryImpl implements PttRepository {
  final AppDatabase _db;

  PttRepositoryImpl(this._db);

  @override
  Future<List<PttChannel>> getChannels() async {
    final db = await _db.database;
    final maps = await db.query('ptt_channels');
    return maps.map((m) => PttChannel.fromMap(m)).toList();
  }

  @override
  Future<List<PttTalkSpurtLog>> getTalkSpurtLogs({String? channelId}) async {
    final db = await _db.database;
    final maps = await db.query(
      'ptt_talk_spurt_logs',
      where: channelId != null ? 'channelId = ?' : null,
      whereArgs: channelId != null ? [channelId] : null,
      orderBy: 'startedAt DESC',
      limit: 50,
    );
    return maps.map((m) => PttTalkSpurtLog.fromMap(m)).toList();
  }

  @override
  Future<void> logTalkSpurt(PttTalkSpurtLog log) async {
    final db = await _db.database;
    await db.insert('ptt_talk_spurt_logs', log.toMap());
  }

  @override
  Future<void> clearTalkSpurtLogs({String? channelId}) async {
    final db = await _db.database;
    if (channelId != null) {
      await db.delete(
        'ptt_talk_spurt_logs',
        where: 'channelId = ?',
        whereArgs: [channelId],
      );
    } else {
      await db.delete('ptt_talk_spurt_logs');
    }
  }
}
