import 'package:hive/hive.dart';
part 'manage_services_local.g.dart';

@HiveType(typeId: 160)
class ManageServicesLocal extends HiveObject {
  @HiveField(0)
  String uuid;

  @HiveField(1)
  bool isOn;

  ManageServicesLocal({
    required this.uuid,
    required this.isOn,
  });
}
