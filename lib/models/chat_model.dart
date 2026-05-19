// Chat and Message Models
class ChatModel {
  final String id;
  final List<String> participants;
  final String participant1Id;
  final String participant1Name;
  final String participant1Image;
  final String participant2Id;
  final String participant2Name;
  final String participant2Image;
  final String? lastMessage;
  final String? lastMessageSenderId;
  final DateTime? lastMessageTime;
  final int unreadCount;
  final bool isActive;
  final DateTime createdAt;

  ChatModel({
    required this.id,
    required this.participants,
    required this.participant1Id,
    required this.participant1Name,
    required this.participant1Image,
    required this.participant2Id,
    required this.participant2Name,
    required this.participant2Image,
    this.lastMessage,
    this.lastMessageSenderId,
    this.lastMessageTime,
    this.unreadCount = 0,
    this.isActive = true,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'participants': participants,
      'participant1Id': participant1Id,
      'participant1Name': participant1Name,
      'participant1Image': participant1Image,
      'participant2Id': participant2Id,
      'participant2Name': participant2Name,
      'participant2Image': participant2Image,
      'lastMessage': lastMessage,
      'lastMessageSenderId': lastMessageSenderId,
      'lastMessageTime': lastMessageTime?.toIso8601String(),
      'unreadCount': unreadCount,
      'isActive': isActive,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory ChatModel.fromMap(Map<String, dynamic> map, String id) {
    return ChatModel(
      id: id,
      participants: List<String>.from(map['participants'] ?? []),
      participant1Id: map['participant1Id'] ?? '',
      participant1Name: map['participant1Name'] ?? '',
      participant1Image: map['participant1Image'] ?? '',
      participant2Id: map['participant2Id'] ?? '',
      participant2Name: map['participant2Name'] ?? '',
      participant2Image: map['participant2Image'] ?? '',
      lastMessage: map['lastMessage'],
      lastMessageSenderId: map['lastMessageSenderId'],
      lastMessageTime: map['lastMessageTime'] != null 
          ? DateTime.parse(map['lastMessageTime']) 
          : null,
      unreadCount: map['unreadCount'] ?? 0,
      isActive: map['isActive'] ?? true,
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  ChatModel copyWith({
    String? lastMessage,
    String? lastMessageSenderId,
    DateTime? lastMessageTime,
    int? unreadCount,
    bool? isActive,
  }) {
    return ChatModel(
      id: this.id,
      participants: this.participants,
      participant1Id: this.participant1Id,
      participant1Name: this.participant1Name,
      participant1Image: this.participant1Image,
      participant2Id: this.participant2Id,
      participant2Name: this.participant2Name,
      participant2Image: this.participant2Image,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageSenderId: lastMessageSenderId ?? this.lastMessageSenderId,
      lastMessageTime: lastMessageTime ?? this.lastMessageTime,
      unreadCount: unreadCount ?? this.unreadCount,
      isActive: isActive ?? this.isActive,
      createdAt: this.createdAt,
    );
  }
}

// Message Model
class MessageModel {
  final String id;
  final String chatId;
  final String senderId;
  final String senderName;
  final String content;
  final String type; // 'text', 'image', 'offer', 'order_update'
  final String? attachmentUrl;
  final String? offerId;
  final bool isRead;
  final bool isDelivered;
  final DateTime createdAt;

  MessageModel({
    required this.id,
    required this.chatId,
    required this.senderId,
    required this.senderName,
    required this.content,
    this.type = 'text',
    this.attachmentUrl,
    this.offerId,
    this.isRead = false,
    this.isDelivered = false,
    required this.createdAt,
  });

  bool get isText => type == 'text';
  bool get isImage => type == 'image';
  bool get isOffer => type == 'offer';
  bool get isOrderUpdate => type == 'order_update';

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'chatId': chatId,
      'senderId': senderId,
      'senderName': senderName,
      'content': content,
      'type': type,
      'attachmentUrl': attachmentUrl,
      'offerId': offerId,
      'isRead': isRead,
      'isDelivered': isDelivered,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory MessageModel.fromMap(Map<String, dynamic> map, String id) {
    return MessageModel(
      id: id,
      chatId: map['chatId'] ?? '',
      senderId: map['senderId'] ?? '',
      senderName: map['senderName'] ?? '',
      content: map['content'] ?? '',
      type: map['type'] ?? 'text',
      attachmentUrl: map['attachmentUrl'],
      offerId: map['offerId'],
      isRead: map['isRead'] ?? false,
      isDelivered: map['isDelivered'] ?? false,
      createdAt: DateTime.parse(map['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  MessageModel copyWith({
    bool? isRead,
    bool? isDelivered,
  }) {
    return MessageModel(
      id: this.id,
      chatId: this.chatId,
      senderId: this.senderId,
      senderName: this.senderName,
      content: this.content,
      type: this.type,
      attachmentUrl: this.attachmentUrl,
      offerId: this.offerId,
      isRead: isRead ?? this.isRead,
      isDelivered: isDelivered ?? this.isDelivered,
      createdAt: this.createdAt,
    );
  }
}
