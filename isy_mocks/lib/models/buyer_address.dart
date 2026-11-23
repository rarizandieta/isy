import 'package:flutter/material.dart';

/// Tipo de dirección según ENUM address_type de PostgreSQL.
enum AddressType { home, work, other }

extension AddressTypeX on AddressType {
  String get label => switch (this) {
        AddressType.home => 'Casa',
        AddressType.work => 'Trabajo',
        AddressType.other => 'Otro',
      };

  IconData get icon => switch (this) {
        AddressType.home => Icons.home_rounded,
        AddressType.work => Icons.work_rounded,
        AddressType.other => Icons.location_on_rounded,
      };
}

/// Dirección guardada de un comprador (tabla buyer_addresses).
class BuyerAddress {
  final String id;
  final String userId;
  final String label;
  final AddressType addressType;
  final String contactName;
  final String phone;
  final String country;
  final String state;
  final String city;
  final String zone;
  final String addressLine1;
  final String? addressLine2;
  final String? reference;
  final double latitude;
  final double longitude;
  final bool isDefault;
  final bool isActive;
  final DateTime createdAt;

  const BuyerAddress({
    required this.id,
    required this.userId,
    required this.label,
    required this.addressType,
    required this.contactName,
    required this.phone,
    this.country = 'Guatemala',
    this.state = 'Guatemala',
    this.city = 'Guatemala',
    required this.zone,
    required this.addressLine1,
    this.addressLine2,
    this.reference,
    this.latitude = 14.5901,
    this.longitude = -90.5050,
    this.isDefault = false,
    this.isActive = true,
    required this.createdAt,
  });

  /// Dirección formateada legible para tarjetas y headers.
  String get formattedSummary => '$addressLine1${zone.isNotEmpty ? ', $zone' : ''}';

  String get fullAddress {
    final parts = [
      addressLine1,
      if (addressLine2 != null && addressLine2!.isNotEmpty) addressLine2!,
      if (zone.isNotEmpty) zone,
      city,
    ];
    return parts.join(', ');
  }

  BuyerAddress copyWith({
    String? label,
    AddressType? addressType,
    String? contactName,
    String? phone,
    String? country,
    String? state,
    String? city,
    String? zone,
    String? addressLine1,
    String? addressLine2,
    String? reference,
    double? latitude,
    double? longitude,
    bool? isDefault,
    bool? isActive,
  }) {
    return BuyerAddress(
      id: id,
      userId: userId,
      label: label ?? this.label,
      addressType: addressType ?? this.addressType,
      contactName: contactName ?? this.contactName,
      phone: phone ?? this.phone,
      country: country ?? this.country,
      state: state ?? this.state,
      city: city ?? this.city,
      zone: zone ?? this.zone,
      addressLine1: addressLine1 ?? this.addressLine1,
      addressLine2: addressLine2 ?? this.addressLine2,
      reference: reference ?? this.reference,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      isDefault: isDefault ?? this.isDefault,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt,
    );
  }
}
