// Fiverr-like Order Model
class OrderModel {
  final String id;
  final String gigId;
  final String? gigTitle;
  final String? gigImage;
  
  final String clientId;
  final String clientName;
  final String clientImage;
  
  final String freelancerId;
  final String freelancerName;
  final String freelancerImage;
  
  final String packageType; // 'basic', 'standard', 'premium', 'custom'
  final double price;
  
  final String status; // 'pending', 'in_progress', 'delivered', 'completed', 'cancelled'
  final String? requirements;
  final String? deliveryNote;
  final String? revisionRequest;
  final String? disputeReason;
  
  final DateTime createdAt;
  final DateTime deliveryDate;
  final DateTime? deliveredAt;
  final DateTime? completedAt;
  
  final int revisionCount;
  final int maxRevisions;
  
  final bool hasReview;
  final double? reviewRating;
  final String? reviewComment;

  OrderModel({
    required this.id,
    required this.gigId,
    this.gigTitle,
    this.gigImage,
    required this.clientId,
    required this.clientName,
    required this.clientImage,
    required this.freelancerId,
    required this.freelancerName,
    required this.freelancerImage,
    required this.packageType,
    required this.price,
    this.status = 'pending',
    this.requirements,
    this.deliveryNote,
    this.revisionRequest,
    required this.createdAt,
    required this.deliveryDate,
    this.deliveredAt,
    this.completedAt,
    this.revisionCount = 0,
    required this.maxRevisions,
    this.hasReview = false,
    this.reviewRating,
    this.reviewComment,
    this.disputeReason,
  });

  bool get isPending => status == 'pending';
  bool get isInProgress => status == 'in_progress';
  bool get isDelivered => status == 'delivered';
  bool get isCompleted => status == 'completed';
  bool get isCancelled => status == 'cancelled';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'gigId': gigId,
      'gigTitle': gigTitle,
      'gigImage': gigImage,
      'clientId': clientId,
      'clientName': clientName,
      'clientImage': clientImage,
      'freelancerId': freelancerId,
      'freelancerName': freelancerName,
      'freelancerImage': freelancerImage,
      'packageType': packageType,
      'price': price,
      'status': status,
      'requirements': requirements,
      'deliveryNote': deliveryNote,
      'revisionRequest': revisionRequest,
      'createdAt': createdAt.toIso8601String(),
      'deliveryDate': deliveryDate.toIso8601String(),
      'deliveredAt': deliveredAt?.toIso8601String(),
      'completedAt': completedAt?.toIso8601String(),
      'revisionCount': revisionCount,
      'maxRevisions': maxRevisions,
      'hasReview': hasReview,
      'reviewRating': reviewRating,
      'reviewComment': reviewComment,
      'disputeReason': disputeReason,
    };
  }

  factory OrderModel.fromMap(Map<String, dynamic> map, String id) {
    return OrderModel(
      id: id,
      gigId: map['gigId'] ?? '',
      gigTitle: map['gigTitle'],
      gigImage: map['gigImage'],
      clientId: map['clientId'] ?? '',
      clientName: map['clientName'] ?? '',
      clientImage: map['clientImage'] ?? '',
      freelancerId: map['freelancerId'] ?? '',
      freelancerName: map['freelancerName'] ?? '',
      freelancerImage: map['freelancerImage'] ?? '',
      packageType: map['packageType'] ?? 'basic',
      price: map['price']?.toDouble() ?? 0.0,
      status: map['status'] ?? 'pending',
      requirements: map['requirements'],
      deliveryNote: map['deliveryNote'],
      revisionRequest: map['revisionRequest'],
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
      deliveryDate: DateTime.parse(map['deliveryDate'] ?? DateTime.now().toIso8601String()),
      deliveredAt: map['deliveredAt'] != null 
          ? DateTime.parse(map['deliveredAt']) 
          : null,
      completedAt: map['completedAt'] != null 
          ? DateTime.parse(map['completedAt']) 
          : null,
      revisionCount: map['revisionCount'] ?? 0,
      maxRevisions: map['maxRevisions'] ?? 1,
      hasReview: map['hasReview'] ?? false,
      reviewRating: map['reviewRating']?.toDouble(),
      reviewComment: map['reviewComment'],
      disputeReason: map['disputeReason'],
    );
  }

  OrderModel copyWith({
    String? status,
    String? requirements,
    String? deliveryNote,
    String? revisionRequest,
    DateTime? deliveredAt,
    DateTime? completedAt,
    int? revisionCount,
    bool? hasReview,
    double? reviewRating,
    String? reviewComment,
  }) {
    return OrderModel(
      id: this.id,
      gigId: this.gigId,
      gigTitle: this.gigTitle,
      gigImage: this.gigImage,
      clientId: this.clientId,
      clientName: this.clientName,
      clientImage: this.clientImage,
      freelancerId: this.freelancerId,
      freelancerName: this.freelancerName,
      freelancerImage: this.freelancerImage,
      packageType: this.packageType,
      price: this.price,
      status: status ?? this.status,
      requirements: requirements ?? this.requirements,
      deliveryNote: deliveryNote ?? this.deliveryNote,
      revisionRequest: revisionRequest ?? this.revisionRequest,
      createdAt: this.createdAt,
      deliveryDate: this.deliveryDate,
      deliveredAt: deliveredAt ?? this.deliveredAt,
      completedAt: completedAt ?? this.completedAt,
      revisionCount: revisionCount ?? this.revisionCount,
      maxRevisions: this.maxRevisions,
      hasReview: hasReview ?? this.hasReview,
      reviewRating: reviewRating ?? this.reviewRating,
      reviewComment: reviewComment ?? this.reviewComment,
    );
  }
}

// Custom Offer Model (For direct offers in chat)
class OfferModel {
  final String id;
  final String chatId;
  final String senderId; // Freelancer who sends offer
  final String senderName;
  final String receiverId; // Client who receives
  final String receiverName;
  
  final String title;
  final String description;
  final double price;
  final int deliveryDays;
  final int revisions;
  final List<String> services;
  
  final String status; // 'pending', 'accepted', 'declined', 'expired'
  final DateTime createdAt;
  final DateTime expiryDate;
  final DateTime? acceptedAt;

  OfferModel({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.receiverId,
    required this.receiverName,
    required this.title,
    required this.description,
    required this.price,
    required this.deliveryDays,
    this.revisions = 1,
    required this.services,
    this.status = 'pending',
    required this.createdAt,
    required this.expiryDate,
    this.acceptedAt,
  });

  bool get isPending => status == 'pending';
  bool get isAccepted => status == 'accepted';
  bool get isDeclined => status == 'declined';
  bool get isExpired => status == 'expired' || DateTime.now().isAfter(expiryDate);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chatId': chatId,
      'senderId': senderId,
      'senderName': senderName,
      'receiverId': receiverId,
      'receiverName': receiverName,
      'title': title,
      'description': description,
      'price': price,
      'deliveryDays': deliveryDays,
      'revisions': revisions,
      'services': services,
      'status': status,
      'createdAt': createdAt.toIso8601String(),
      'expiryDate': expiryDate.toIso8601String(),
      'acceptedAt': acceptedAt?.toIso8601String(),
    };
  }

  factory OfferModel.fromMap(Map<String, dynamic> map, String id) {
    return OfferModel(
      id: id,
      chatId: map['chatId'] ?? '',
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? '',
      receiverId: map['receiverId'] ?? '',
      receiverName: map['receiverName'] ?? '',
      title: map['title'] ?? '',
      description: map['description'] ?? '',
      price: map['price']?.toDouble() ?? 0.0,
      deliveryDays: map['deliveryDays'] ?? 1,
      revisions: map['revisions'] ?? 1,
      services: List<String>.from(map['services'] ?? []),
      status: map['status'] ?? 'pending',
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
      expiryDate: DateTime.parse(map['expiryDate'] ?? DateTime.now().toIso8601String()),
      acceptedAt: map['acceptedAt'] != null 
          ? DateTime.parse(map['acceptedAt']) 
          : null,
    );
  }
}
