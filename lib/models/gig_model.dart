// Fiverr-like Gig Model
class GigModel {
  final String id;
  final String freelancerId;
  final String freelancerName;
  final String freelancerImage;
  final bool freelancerVerified;
  final double? freelancerRating;
  
  final String title;
  final String description;
  final String category;
  final String subcategory;
  final List<String> tags;
  
  // Pricing Packages (Fiverr style)
  final PackageModel basicPackage;
  final PackageModel? standardPackage;
  final PackageModel? premiumPackage;
  
  // Media
  final List<String> images;
  final String? videoUrl;
  
  // Gig Details
  final List<String> servicesIncluded;
  final String? requirements;
  final int deliveryDays;
  final int revisions;
  
  // Stats
  final int views;
  final int ordersCompleted;
  final double rating;
  final int reviewCount;
  
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  GigModel({
    required this.id,
    required this.freelancerId,
    required this.freelancerName,
    required this.freelancerImage,
    this.freelancerVerified = false,
    this.freelancerRating,
    required this.title,
    required this.description,
    required this.category,
    required this.subcategory,
    required this.tags,
    required this.basicPackage,
    this.standardPackage,
    this.premiumPackage,
    required this.images,
    this.videoUrl,
    required this.servicesIncluded,
    this.requirements,
    required this.deliveryDays,
    this.revisions = 1,
    this.views = 0,
    this.ordersCompleted = 0,
    this.rating = 0.0,
    this.reviewCount = 0,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  // Get starting price
  double get startingPrice => basicPackage.price;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'freelancerId': freelancerId,
      'freelancerName': freelancerName,
      'freelancerImage': freelancerImage,
      'freelancerVerified': freelancerVerified,
      'freelancerRating': freelancerRating,
      'title': title,
      'description': description,
      'category': category,
      'subcategory': subcategory,
      'tags': tags,
      'basicPackage': basicPackage.toMap(),
      'standardPackage': standardPackage?.toMap(),
      'premiumPackage': premiumPackage?.toMap(),
      'images': images,
      'videoUrl': videoUrl,
      'servicesIncluded': servicesIncluded,
      'requirements': requirements,
      'deliveryDays': deliveryDays,
      'revisions': revisions,
      'views': views,
      'ordersCompleted': ordersCompleted,
      'rating': rating,
      'reviewCount': reviewCount,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
    };
  }

  factory GigModel.fromMap(Map<String, dynamic> map, String id) {
    return GigModel(
      id: id,
      freelancerId: map['freelancerId'] ?? '',
      freelancerName: map['freelancerName'] ?? '',
      freelancerImage: map['freelancerImage'] ?? '',
      freelancerVerified: map['freelancerVerified'] ?? false,
      freelancerRating: map['freelancerRating']?.toDouble(),
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      category: map['category'] ?? '',
      subcategory: map['subcategory'] ?? '',
      tags: List<String>.from(map['tags'] ?? []),
      basicPackage: PackageModel.fromMap(map['basicPackage'] ?? {}),
      standardPackage: map['standardPackage'] != null 
          ? PackageModel.fromMap(map['standardPackage']) 
          : null,
      premiumPackage: map['premiumPackage'] != null 
          ? PackageModel.fromMap(map['premiumPackage']) 
          : null,
      images: List<String>.from(map['images'] ?? []),
      videoUrl: map['videoUrl'],
      servicesIncluded: List<String>.from(map['servicesIncluded'] ?? []),
      requirements: map['requirements'],
      deliveryDays: map['deliveryDays'] ?? 1,
      revisions: map['revisions'] ?? 1,
      views: map['views'] ?? 0,
      ordersCompleted: map['ordersCompleted'] ?? 0,
      rating: map['rating']?.toDouble() ?? 0.0,
      reviewCount: map['reviewCount'] ?? 0,
      isActive: map['isActive'] ?? true,
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
      updatedAt: DateTime.parse(map['updatedAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  GigModel copyWith({
    String? title,
    String? description,
    List<String>? tags,
    PackageModel? basicPackage,
    PackageModel? standardPackage,
    PackageModel? premiumPackage,
    List<String>? images,
    String? videoUrl,
    List<String>? servicesIncluded,
    String? requirements,
    int? deliveryDays,
    int? revisions,
    bool? isActive,
    DateTime? updatedAt,
  }) {
    return GigModel(
      id: this.id,
      freelancerId: this.freelancerId,
      freelancerName: this.freelancerName,
      freelancerImage: this.freelancerImage,
      freelancerVerified: this.freelancerVerified,
      freelancerRating: this.freelancerRating,
      title: title ?? this.title,
      description: description ?? this.description,
      category: this.category,
      subcategory: this.subcategory,
      tags: tags ?? this.tags,
      basicPackage: basicPackage ?? this.basicPackage,
      standardPackage: standardPackage ?? this.standardPackage,
      premiumPackage: premiumPackage ?? this.premiumPackage,
      images: images ?? this.images,
      videoUrl: videoUrl ?? this.videoUrl,
      servicesIncluded: servicesIncluded ?? this.servicesIncluded,
      requirements: requirements ?? this.requirements,
      deliveryDays: deliveryDays ?? this.deliveryDays,
      revisions: revisions ?? this.revisions,
      views: this.views,
      ordersCompleted: this.ordersCompleted,
      rating: this.rating,
      reviewCount: this.reviewCount,
      isActive: isActive ?? this.isActive,
      createdAt: this.createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }
}

// Pricing Package Model (Fiverr style packages)
class PackageModel {
  final String name;
  final String description;
  final double price;
  final int deliveryDays;
  final int revisions;
  final List<String> features;

  PackageModel({
    required this.name,
    required this.description,
    required this.price,
    required this.deliveryDays,
    this.revisions = 1,
    required this.features,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'description': description,
      'price': price,
      'deliveryDays': deliveryDays,
      'revisions': revisions,
      'features': features,
    };
  }

  factory PackageModel.fromMap(Map<String, dynamic> map) {
    return PackageModel(
      name: map['name'] ?? 'Basic',
      description: map['description'] ?? '',
      price: map['price']?.toDouble() ?? 0.0,
      deliveryDays: map['deliveryDays'] ?? 1,
      revisions: map['revisions'] ?? 1,
      features: List<String>.from(map['features'] ?? []),
    );
  }
}
