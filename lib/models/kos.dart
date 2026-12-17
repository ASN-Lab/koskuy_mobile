class Kos {
  final int id;
  final String title;
  final String description;
  final int pricePerMonth;
  final String genderType;
  final double? latitude;
  final double? longitude;
  final String address;
  final bool isAvailable;
  final Owner? owner;
  final List<KosImage> images;
  final List<KosFacility> facilities;

  const Kos({
    required this.id,
    required this.title,
    required this.description,
    required this.pricePerMonth,
    required this.genderType,
    this.latitude,
    this.longitude,
    required this.address,
    required this.isAvailable,
    this.owner,
    required this.images,
    required this.facilities,
  });

  factory Kos.fromJson(Map<String, dynamic> json) {
    return Kos(
      id: _toInt(json['id']),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      pricePerMonth: _toInt(json['price_per_month']),
      genderType: json['gender_type']?.toString() ?? '',
      latitude: _toDouble(json['latitude']),
      longitude: _toDouble(json['longitude']),
      address: json['address']?.toString() ?? '',
      isAvailable: _toBool(json['is_available'], true),
      owner: json['owner'] is Map
          ? Owner.fromJson(
              Map<String, dynamic>.from(json['owner']),
            )
          : null,
      images: json['images'] is List
          ? (json['images'] as List)
              .whereType()
              .map(
                (e) => KosImage.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : [],
      facilities: json['facilities'] is List
          ? (json['facilities'] as List)
              .whereType()
              .map(
                (e) => KosFacility.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : [],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'price_per_month': pricePerMonth,
        'gender_type': genderType,
        'latitude': latitude,
        'longitude': longitude,
        'address': address,
        'is_available': isAvailable,
        'owner': owner?.toJson(),
        'images': images.map((e) => e.toJson()).toList(),
        'facilities': facilities.map((e) => e.toJson()).toList(),
      };

  static int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is double) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static bool _toBool(dynamic value, bool defaultValue) {
    if (value == null) return defaultValue;
    if (value is bool) return value;
    if (value is num) return value != 0;

    final text = value.toString().toLowerCase();

    if (text == '1' || text == 'true') return true;
    if (text == '0' || text == 'false') return false;

    return defaultValue;
  }
}

class Owner {
  final int id;
  final String name;
  final String email;
  final String? phone;

  const Owner({
    required this.id,
    required this.name,
    required this.email,
    this.phone,
  });

  factory Owner.fromJson(Map<String, dynamic> json) {
    return Owner(
      id: json['id'] is int
          ? json['id']
          : int.tryParse('${json['id']}') ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'phone': phone,
      };
}

class KosImage {
  final int id;
  final String imagePath;
  final String? url;

  const KosImage({
    required this.id,
    required this.imagePath,
    this.url,
  });

  factory KosImage.fromJson(Map<String, dynamic> json) {
    return KosImage(
      id: json['id'] is int
          ? json['id']
          : int.tryParse('${json['id']}') ?? 0,
      imagePath: json['image_path']?.toString() ?? '',
      url: json['url']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'image_path': imagePath,
        'url': url,
      };
}

class KosFacility {
  final int id;
  final String facilityName;

  const KosFacility({
    required this.id,
    required this.facilityName,
  });

  factory KosFacility.fromJson(Map<String, dynamic> json) {
    return KosFacility(
      id: json['id'] is int
          ? json['id']
          : int.tryParse('${json['id']}') ?? 0,
      facilityName: json['facility_name']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'facility_name': facilityName,
      };
}