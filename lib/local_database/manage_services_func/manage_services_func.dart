import 'package:hive/hive.dart';
import 'package:stockall/classes/manage_services/manage_services_local.dart';
import 'package:stockall/constants/calculations.dart';
import 'package:stockall/local_database/hive_box_helper.dart';
import 'package:stockall/main.dart';

class ManageServicesFunc {
  static final ManageServicesFunc instance =
      ManageServicesFunc._internal();
  factory ManageServicesFunc() => instance;
  ManageServicesFunc._internal();
  late Box<ManageServicesLocal> manageServicesBox;
  final String manageServicesBoxName =
      'manageServicesBoxStockall';
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized && manageServicesBox.isOpen) return;
    try {
      if (!Hive.isAdapterRegistered(
        ManageServicesLocalAdapter().typeId,
      )) {
        Hive.registerAdapter(ManageServicesLocalAdapter());
      }

      manageServicesBox =
          await openBoxSafely<ManageServicesLocal>(
            manageServicesBoxName,
          );
      _initialized = true;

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
    if (!_initialized || !manageServicesBox.isOpen) {
      return null;
    }
    return manageServicesBox.values.isNotEmpty
        ? manageServicesBox.values.first
        : null;
  }

  Future<int> insertManageServicesLocal(
    ManageServicesLocal manageServices,
  ) async {
    try {
      if (!_initialized || !manageServicesBox.isOpen) {
        await init();
      }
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
      if (!_initialized || !manageServicesBox.isOpen) {
        await init();
      }
      var temp = getManageServicesLocal();
      if (temp != null) {
        temp.isOn = value;
        await insertManageServicesLocal(temp);
        return 1;
      } else {
        await insertManageServicesLocal(
          ManageServicesLocal(uuid: uuidGen(), isOn: value),
        );
        return 1;
      }
    } catch (e) {
      await mainLocalLog(
        'Error Toggling Manage Services Local Value: ${e.toString()}',
      );
      return 0;
    }
  }

  Future clearManageServicesLocals() async {
    if (!_initialized || !manageServicesBox.isOpen) return;
    await manageServicesBox.clear();
    await mainLocalLog(
      'Offline ManageServicesLocal Cleared',
    );
  }
}
