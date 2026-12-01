import 'package:hive/hive.dart';
import 'package:stockall/classes/manage_services/manage_services_local.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/main.dart';

class ManageServicesFunc {
  static final ManageServicesFunc instance =
      ManageServicesFunc._internal();
  factory ManageServicesFunc() => instance;
  ManageServicesFunc._internal();
  late Box<ManageServicesLocal> manageServicesBox;
  final String manageServicesBoxName =
      'manageServicesBoxStockall';

  Future<void> init() async {
    try {
      Hive.registerAdapter(ManageServicesLocalAdapter());

      manageServicesBox = await Hive.openBox(
        manageServicesBoxName,
      );

      // Initialize default value
      if (manageServicesBox.isEmpty) {
        await insertManageServicesLocal(
          ManageServicesLocal(uuid: uuidGen(), isOn: false),
        );
      }

      await mainLocalLog(
        '✅App ManageServicesLocal Box Initialized',
      );
    } catch (e, s) {
      await mainLocalLog(
        'Error Initializing Manage Services Local Box: ${e.toString()}',
        error: e,
        stackTrace: s,
      );
    }
  }

  ManageServicesLocal? getManageServicesLocal() {
    return manageServicesBox.values.isNotEmpty
        ? manageServicesBox.values.first
        : null;
  }

  Future<int> insertManageServicesLocal(
    ManageServicesLocal manageServices,
  ) async {
    try {
      await manageServicesBox.put(
        manageServices.uuid,
        manageServices,
      );
      await mainLocalLog(
        'ManageServicesLocal inserted Success',
      );
      return 1;
    } catch (e) {
      await mainLocalLog(
        '❌❌ Insert ManageServicesLocal Offline Error: ${e.toString()}',
      );
      return 0;
    }
  }

  Future<int> toggleManageServicesLocal({
    required bool value,
  }) async {
    try {
      var temp = getManageServicesLocal();
      if (temp != null) {
        temp.isOn = value;
        await insertManageServicesLocal(temp);
        return 1;
      } else {
        return 0;
      }
    } catch (e) {
      await mainLocalLog(
        'Error Toggling Manage Services Local Value: ${e.toString()}',
      );
      return 0;
    }
  }

  Future clearManageServicesLocals() async {
    await manageServicesBox.clear();
    await mainLocalLog(
      'Offline ManageServicesLocal Cleared',
    );
  }
}
