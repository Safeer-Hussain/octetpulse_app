import '../entities/ptt_channel.dart';

abstract class PttRepository {
  Future<List<PttChannel>> getChannels();
  Future<List<PttTalkSpurtLog>> getTalkSpurtLogs({String? channelId});
  Future<void> logTalkSpurt(PttTalkSpurtLog log);
  Future<void> clearTalkSpurtLogs({String? channelId});
}
