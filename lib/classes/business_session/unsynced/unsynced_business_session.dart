import 'package:hive/hive.dart';
import 'package:stockall/classes/business_session/business_session.dart';

part 'unsynced_business_session.g.dart';

@HiveType(typeId: 192)
class UnsyncedBusinessSession extends HiveObject {
  @HiveField(0)
  BusinessSession session;

  /// 'upsert' (open or close)
  @HiveField(1)
  String action;

  UnsyncedBusinessSession({
    required this.session,
    this.action = 'upsert',
  });
}
