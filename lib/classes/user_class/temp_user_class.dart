import 'package:hive/hive.dart';

part 'temp_user_class.g.dart';

@HiveType(typeId: 0)
class TempUserClass extends HiveObject {
  @HiveField(0)
  String? userId;

  @HiveField(1)
  DateTime? createdAt;

  @HiveField(2)
  String? password;

  @HiveField(3)
  String name;

  @HiveField(4)
  String? lastName;

  @HiveField(5)
  String? email;

  @HiveField(6)
  String? phone;

  @HiveField(7)
  String role;

  @HiveField(8)
  String? authUserId;

  @HiveField(9)
  String? departmentName;

  @HiveField(10)
  String? departmentUuid;

  @HiveField(11)
  String? pin;

  @HiveField(12)
  List<String>? departmentUuids;

  @HiveField(13)
  List<String> access;

  @HiveField(14)
  String? username;

  @HiveField(15)
  bool isStaffAccount;

  @HiveField(16)
  bool isActive;

  @HiveField(17)
  String? roleUuid;

  TempUserClass({
    this.userId,
    this.createdAt,
    this.password,
    required this.name,
    this.lastName,
    this.email,
    this.phone,
    required this.role,
    this.authUserId,
    this.departmentName,
    this.departmentUuid,
    this.pin,
    required this.departmentUuids,
    required this.access,
    this.username,
    this.isStaffAccount = false,
    this.isActive = true,
    this.roleUuid,
  });

  /// Display identifier: prefers email, falls back to @username, then empty.
  String get displayContactOrUsername {
    if (email != null && email!.trim().isNotEmpty) {
      return email!.trim();
    }
    if (username != null && username!.trim().isNotEmpty) {
      return '@${username!.trim()}';
    }
    return '';
  }

  factory TempUserClass.fromJson(
    Map<String, dynamic> json,
  ) {
    return TempUserClass(
      userId: json['user_id'],
      createdAt: DateTime.tryParse(
        json['created_at'] ?? '',
      ),
      name: json['name'],
      lastName: json['last_name'] as String?,
      email: json['email'] as String?,
      phone: json['phone'],
      role: json['role'] ?? '',
      authUserId: json['auth_user_id'],
      password: json['password'] as String?,
      departmentUuid: json['department_uuid'],
      departmentName: json['department_name'],
      pin: json['pin'],
      departmentUuids:
          (json['department_uuids'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList(),
      access:
          (json['access'] as List<dynamic>?)
              ?.map((e) => e as String)
              .toList() ??
          [],
      username: json['username'] as String?,
      isStaffAccount: json['is_staff_account'] as bool? ?? false,
      isActive: json['is_active'] as bool? ?? true,
      roleUuid: json['role_uuid'] as String?,
    );
  }

  Map<String, dynamic> toJson({bool includeUserId = true}) {
    final map = {
      'name': name,
      'last_name': lastName,
      'email': email,
      'phone': phone,
      'role': role,
      'password': password,
      'auth_user_id': authUserId,
      'department_uuid': departmentUuid,
      'department_name': departmentName,
      'pin': pin,
      'department_uuids': departmentUuids,
      'access': access,
      'username': username,
      'is_staff_account': isStaffAccount,
      'is_active': isActive,
      if (roleUuid != null) 'role_uuid': roleUuid,
    };

    if (includeUserId && userId != null) {
      map['user_id'] = userId;
    }
    if (createdAt != null) {
      map['created_at'] = createdAt!.toIso8601String();
    }

    return map;
  }
}
