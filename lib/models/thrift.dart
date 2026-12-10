class ThriftProduct {
  final int id;
  final String title;
  final String description;
  final int price;
  final String conditionStatus;
  final bool isSold;
  final DateTime? createdAt;
  final Category? category;
  final Owner? seller;
  final List<ThriftImage> images;

  const ThriftProduct({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.conditionStatus,
    required this.isSold,
    this.createdAt,
    this.category,
    this.seller,
    required this.images,
  });

  factory ThriftProduct.fromJson(Map<String, dynamic> json) {
    return ThriftProduct(
      id: _toInt(json['id']),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: _toInt(json['price']),
      conditionStatus: json['condition_status']?.toString() ?? '',
      isSold: _toBool(json['is_sold']),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      category: json['category'] is Map<String, dynamic>
          ? Category.fromJson(json['category'] as Map<String, dynamic>)
          : null,
      seller: json['seller'] is Map<String, dynamic>
          ? Owner.fromJson(json['seller'] as Map<String, dynamic>)
          : null,
      images: (json['images'] as List?)
                    ?.where((item) => item is Map)
                    .map((item) => ThriftImage.fromJson(Map.from(item as Map)))
                    .toList() ??
                [],
    );
  }

  bool get isNew {
    if (createdAt == null) return false;
    return createdAt!.isAfter(DateTime.now().subtract(const Duration(days: 14)));
  }

  String get formattedPrice => _formatPrice(price);

  String get formattedCondition {
    if (conditionStatus.isEmpty) return 'Kondisi tidak dicantumkan';

    return conditionStatus
        .replaceAll('_', ' ')
        .split(' ')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
        )
        .join(' ');
  }

  String get categoryName => category?.name ?? 'Tanpa kategori';

  String get sellerName => seller?.name ?? 'Penjual';

  String get shortSellerName {
    final name = seller?.name ?? '';
    if (name.length <= 18) return name;
    return '${name.substring(0, 18)}...';
  }

  String? get primaryImageUrl {
    if (images.isEmpty) return null;

    final image = images.first;
    if (image.url != null && image.url!.isNotEmpty) {
      return image.url;
    }

    return image.imagePath.isNotEmpty ? image.imagePath : null;
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static bool _toBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;

    final text = value?.toString().toLowerCase();
    return text == 'true' || text == '1';
  }

  static String _formatPrice(int value) {
    return value.toString().replaceAll(
          RegExp(r'\B(?=(\d{3})+(?!\d))'),
          '.',
        );
  }
}

class ThriftImage {
  final int id;
  final String imagePath;
  final String? url;

  const ThriftImage({
    required this.id,
    required this.imagePath,
    this.url,
  });

  factory ThriftImage.fromJson(Map<String, dynamic> json) {
    return ThriftImage(
      id: _toInt(json['id']),
      imagePath: json['image_path']?.toString() ?? '',
      url: json['url']?.toString(),
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class Category {
  final int id;
  final String name;
  final String slug;

  const Category({
    required this.id,
    required this.name,
    required this.slug,
  });

  factory Category.fromJson(Map<String, dynamic> json) {
    return Category(
      id: _toInt(json['id']),
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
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
      id: _toInt(json['id']),
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString() ?? '',
      phone: json['phone']?.toString(),
    );
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}