import 'package:flutter/material.dart';

class CategoryModel {
  final String id;
  final String name;
  final String urduName;
  final String iconName;
  final String? imageUrl;
  final Color accentColor;
  final int vendorCount;

  const CategoryModel({
    required this.id,
    required this.name,
    this.urduName = '',
    required this.iconName,
    this.imageUrl,
    this.accentColor = const Color(0xFF1B5E20),
    this.vendorCount = 0,
  });

  IconData get iconData {
    switch (iconName) {
      case 'eco':
        return Icons.eco_rounded;
      case 'water_drop':
        return Icons.water_drop_rounded;
      case 'set_meal':
        return Icons.set_meal_rounded;
      case 'storefront':
        return Icons.storefront_rounded;
      case 'bakery_dining':
        return Icons.bakery_dining_rounded;
      case 'apple':
        return Icons.local_florist_rounded;
      case 'medication':
        return Icons.medical_services_rounded;
      default:
        return Icons.apps_rounded;
    }
  }

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final colorValue = json['accentColor'] ?? json['accent_color'];
    return CategoryModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      urduName: (json['urduName'] ?? json['urdu_name'] ?? '').toString(),
      iconName: (json['iconName'] ?? json['icon_name'] ?? 'storefront').toString(),
      imageUrl: json['imageUrl'] as String? ?? json['image_url'] as String?,
      accentColor: colorValue is int ? Color(colorValue) : const Color(0xFF1B5E20),
      vendorCount: (json['vendorCount'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'urduName': urduName,
      'iconName': iconName,
      'imageUrl': imageUrl,
      'accentColor': accentColor.toARGB32(),
      'vendorCount': vendorCount,
    };
  }

  CategoryModel copyWith({
    String? id,
    String? name,
    String? urduName,
    String? iconName,
    String? imageUrl,
    Color? accentColor,
    int? vendorCount,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      urduName: urduName ?? this.urduName,
      iconName: iconName ?? this.iconName,
      imageUrl: imageUrl ?? this.imageUrl,
      accentColor: accentColor ?? this.accentColor,
      vendorCount: vendorCount ?? this.vendorCount,
    );
  }
}
