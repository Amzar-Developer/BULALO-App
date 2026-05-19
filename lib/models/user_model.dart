// Fiverr-like User Model for both Clients and Freelancers
class UserModel {
  final String uid;
  final String email;
  final String fullName;
  final String phone;
  final String role; // 'client' or 'freelancer'
  final String? profileImage;
  final String location;
  final bool isVerified;
  final DateTime createdAt;
  final DateTime lastActive;
  
  // Freelancer specific fields
  final String? service;
  final String? qualifications;
  final String? description;
  final double? rating;
  final int? completedOrders;
  final List<String>? skills;
  final double? hourlyRate;
  
  // Stats
  final int totalOrders;
  final int activeOrders;
  
  // Security (Prototype only)
  final String? password;

  UserModel({
    required this.uid,
    required this.email,
    required this.fullName,
    required this.phone,
    required this.role,
    this.profileImage,
    required this.location,
    this.isVerified = false,
    required this.createdAt,
    required this.lastActive,
    this.service,
    this.qualifications,
    this.description,
    this.rating,
    this.completedOrders,
    this.skills,
    this.hourlyRate,
    this.totalOrders = 0,
    this.activeOrders = 0,
    this.password,
  });

  bool get isFreelancer => role == 'freelancer';
  bool get isClient => role == 'client';

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'fullName': fullName,
      'phone': phone,
      'role': role,
      'profileImage': profileImage,
      'location': location,
      'isVerified': isVerified,
      'createdAt': createdAt.toIso8601String(),
      'lastActive': lastActive.toIso8601String(),
      'service': service,
      'qualifications': qualifications,
      'description': description,
      'rating': rating,
      'completedOrders': completedOrders,
      'skills': skills,
      'hourlyRate': hourlyRate,
      'totalOrders': totalOrders,
      'activeOrders': activeOrders,
      'password': password,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map, String uid) {
    return UserModel(
      uid: uid,
      email: map['email'] ?? '',
      fullName: map['fullName'] ?? '',
      phone: map['phone'] ?? '',
      role: map['role'] ?? 'client',
      profileImage: map['profileImage'],
      location: map['location'] ?? 'Not specified',
      isVerified: map['isVerified'] ?? false,
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
      lastActive: DateTime.parse(map['lastActive'] ?? DateTime.now().toIso8601String()),
      service: map['service'],
      qualifications: map['qualifications'],
      description: map['description'],
      rating: map['rating']?.toDouble(),
      completedOrders: map['completedOrders'],
      skills: map['skills'] != null ? List<String>.from(map['skills']) : null,
      hourlyRate: map['hourlyRate']?.toDouble(),
      totalOrders: map['totalOrders'] ?? 0,
      activeOrders: map['activeOrders'] ?? 0,
      password: map['password'],
    );
  }

  UserModel copyWith({
    String? fullName,
    String? phone,
    String? profileImage,
    String? location,
    bool? isVerified,
    DateTime? lastActive,
    String? service,
    String? qualifications,
    String? description,
    double? rating,
    int? completedOrders,
    List<String>? skills,
    double? hourlyRate,
    int? totalOrders,
    int? activeOrders,
  }) {
    return UserModel(
      uid: this.uid,
      email: this.email,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      role: this.role,
      profileImage: profileImage ?? this.profileImage,
      location: location ?? this.location,
      isVerified: isVerified ?? this.isVerified,
      createdAt: this.createdAt,
      lastActive: lastActive ?? this.lastActive,
      service: service ?? this.service,
      qualifications: qualifications ?? this.qualifications,
      description: description ?? this.description,
      rating: rating ?? this.rating,
      completedOrders: completedOrders ?? this.completedOrders,
      skills: skills ?? this.skills,
      hourlyRate: hourlyRate ?? this.hourlyRate,
      totalOrders: totalOrders ?? this.totalOrders,
      activeOrders: activeOrders ?? this.activeOrders,
    );
  }
}
