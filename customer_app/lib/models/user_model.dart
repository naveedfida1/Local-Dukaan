import '../config/constants.dart';

enum UserRole {
  customer,
  vendor,
  admin,
}

extension UserRoleX on UserRole {
  String get key => name;

  String get label {
    switch (this) {
      case UserRole.customer:
        return 'Customer';
      case UserRole.vendor:
        return 'Vendor';
      case UserRole.admin:
        return 'Admin';
    }
  }

  String get statementTitle {
    switch (this) {
      case UserRole.customer:
        return 'Login as Customer';
      case UserRole.vendor:
        return 'Login as Vendor';
      case UserRole.admin:
        return 'Login as Admin';
    }
  }

  String get subtitle {
    switch (this) {
      case UserRole.customer:
        return 'Browse nearby shops, order fresh essentials & track riders live';
      case UserRole.vendor:
        return 'Manage your dukan catalog, pricing & incoming orders in real time';
      case UserRole.admin:
        return 'Monitor marketplace vendors, live orders & platform operations';
    }
  }

  String get demoDigits {
    switch (this) {
      case UserRole.customer:
        return AppConstants.demoCustomerDigits;
      case UserRole.vendor:
        return AppConstants.demoVendorDigits;
      case UserRole.admin:
        return AppConstants.demoAdminDigits;
    }
  }

  String get demoFullPhone {
    switch (this) {
      case UserRole.customer:
        return AppConstants.demoCustomerPhone;
      case UserRole.vendor:
        return AppConstants.demoVendorPhone;
      case UserRole.admin:
        return AppConstants.demoAdminPhone;
    }
  }

  String get demoFormatted {
    final d = demoDigits;
    return '+92 ${d.substring(0, 3)} ${d.substring(3)}';
  }

  String get defaultDisplayName {
    switch (this) {
      case UserRole.customer:
        return 'Muhammad Ali';
      case UserRole.vendor:
        return 'Haji Abdul Rehman';
      case UserRole.admin:
        return 'Zainab Tariq';
    }
  }

  static UserRole fromString(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'vendor':
        return UserRole.vendor;
      case 'admin':
        return UserRole.admin;
      default:
        return UserRole.customer;
    }
  }
}

class SavedAddress {
  final String id;
  final String label;
  final String fullAddress;
  final String area;
  final String landmark;
  final double latitude;
  final double longitude;
  final bool isDefault;

  const SavedAddress({
    required this.id,
    required this.label,
    required this.fullAddress,
    this.area = '',
    this.landmark = '',
    required this.latitude,
    required this.longitude,
    this.isDefault = false,
  });

  factory SavedAddress.fromJson(Map<String, dynamic> json) {
    return SavedAddress(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      label: (json['label'] ?? 'Home').toString(),
      fullAddress: (json['fullAddress'] ?? json['full_address'] ?? '').toString(),
      area: (json['area'] ?? '').toString(),
      landmark: (json['landmark'] ?? '').toString(),
      latitude: (json['latitude'] as num?)?.toDouble() ?? 31.5204,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 74.3587,
      isDefault: json['isDefault'] as bool? ?? json['is_default'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'label': label,
      'fullAddress': fullAddress,
      'area': area,
      'landmark': landmark,
      'latitude': latitude,
      'longitude': longitude,
      'isDefault': isDefault,
    };
  }

  SavedAddress copyWith({
    String? id,
    String? label,
    String? fullAddress,
    String? area,
    String? landmark,
    double? latitude,
    double? longitude,
    bool? isDefault,
  }) {
    return SavedAddress(
      id: id ?? this.id,
      label: label ?? this.label,
      fullAddress: fullAddress ?? this.fullAddress,
      area: area ?? this.area,
      landmark: landmark ?? this.landmark,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isDefault: isDefault ?? this.isDefault,
    );
  }
}

class UserModel {
  final String id;
  final String name;
  final String phone;
  final String email;
  final String? avatarUrl;
  final String address;
  final String area;
  final double? latitude;
  final double? longitude;
  final List<SavedAddress> savedAddresses;
  final String? fcmToken;
  final UserRole role;
  final String? vendorId;
  final DateTime createdAt;

  const UserModel({
    required this.id,
    required this.name,
    required this.phone,
    this.email = '',
    this.avatarUrl,
    this.address = '',
    this.area = 'Gulberg III, Lahore',
    this.latitude,
    this.longitude,
    this.savedAddresses = const [],
    this.fcmToken,
    this.role = UserRole.customer,
    this.vendorId,
    required this.createdAt,
  });

  String get initials {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'LD';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) {
      return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawAddresses = json['savedAddresses'] ?? json['saved_addresses'];
    final addresses = rawAddresses is List
        ? rawAddresses
            .whereType<Map<String, dynamic>>()
            .map(SavedAddress.fromJson)
            .toList()
        : <SavedAddress>[];

    return UserModel(
      id: (json['id'] ?? json['uid'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? 'LocalDukan Customer').toString(),
      phone: (json['phone'] ?? json['phoneNumber'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      avatarUrl: json['avatarUrl'] as String? ?? json['avatar_url'] as String?,
      address: (json['address'] ?? '').toString(),
      area: (json['area'] ?? 'Gulberg III, Lahore').toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      savedAddresses: addresses,
      fcmToken: json['fcmToken'] as String? ?? json['fcm_token'] as String?,
      role: UserRoleX.fromString(json['role']?.toString()),
      vendorId: json['vendorId'] as String? ?? json['vendor_id'] as String?,
      createdAt: _parseDateTime(json['createdAt'] ?? json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'avatarUrl': avatarUrl,
      'address': address,
      'area': area,
      'latitude': latitude,
      'longitude': longitude,
      'savedAddresses': savedAddresses.map((a) => a.toJson()).toList(),
      'fcmToken': fcmToken,
      'role': role.key,
      'vendorId': vendorId,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  UserModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? avatarUrl,
    String? address,
    String? area,
    double? latitude,
    double? longitude,
    List<SavedAddress>? savedAddresses,
    String? fcmToken,
    UserRole? role,
    String? vendorId,
    DateTime? createdAt,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      address: address ?? this.address,
      area: area ?? this.area,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      savedAddresses: savedAddresses ?? this.savedAddresses,
      fcmToken: fcmToken ?? this.fcmToken,
      role: role ?? this.role,
      vendorId: vendorId ?? this.vendorId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static DateTime _parseDateTime(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) {
      return DateTime.tryParse(value) ?? DateTime.now();
    }
    if (value is int) {
      return DateTime.fromMillisecondsSinceEpoch(value);
    }
    return DateTime.now();
  }
}
