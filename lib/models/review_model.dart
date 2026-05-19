class ReviewModel {
  final String id;
  final String gigId;
  final String orderId;
  final String clientId;
  final String clientName;
  final String clientImage;
  final String freelancerId;
  final double rating;
  final String comment;
  final DateTime createdAt;

  ReviewModel({
    required this.id,
    required this.gigId,
    required this.orderId,
    required this.clientId,
    required this.clientName,
    required this.clientImage,
    required this.freelancerId,
    required this.rating,
    required this.comment,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'gigId': gigId,
      'orderId': orderId,
      'clientId': clientId,
      'clientName': clientName,
      'clientImage': clientImage,
      'freelancerId': freelancerId,
      'rating': rating,
      'comment': comment,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ReviewModel.fromMap(Map<String, dynamic> map, String id) {
    return ReviewModel(
      id: id,
      gigId: map['gigId'] ?? '',
      orderId: map['orderId'] ?? '',
      clientId: map['clientId'] ?? '',
      clientName: map['clientName'] ?? 'Anonymous',
      clientImage: map['clientImage'] ?? '',
      freelancerId: map['freelancerId'] ?? '',
      rating: map['rating']?.toDouble() ?? 0.0,
      comment: map['comment'] ?? '',
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }
}
