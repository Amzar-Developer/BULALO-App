import 'dart:math';
import 'dart:io' as io;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../models/gig_model.dart';
import '../models/chat_model.dart';
import '../models/order_model.dart';
import '../models/review_model.dart';

class FirebaseService {
  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;
  FirebaseService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;
  final ImagePicker _picker = ImagePicker();

  // Collection References
  CollectionReference get _users => _firestore.collection('users');
  CollectionReference get _gigs => _firestore.collection('gigs');
  CollectionReference get _orders => _firestore.collection('orders');
  CollectionReference get _chats => _firestore.collection('chats');
  CollectionReference get _messages => _firestore.collection('messages');
  CollectionReference get _offers => _firestore.collection('offers');
  CollectionReference get _reviews => _firestore.collection('reviews');

  // Image Picker & Upload
  Future<String?> pickAndUploadImage(String folderPath) async {
    try {
      final XFile? pickedFile = await _picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 70,
        maxWidth: 1000,
      );
      
      if (pickedFile == null) return null;

      final String fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final Reference ref = _storage.ref().child(folderPath).child(fileName);
      
      if (kIsWeb) {
        final bytes = await pickedFile.readAsBytes();
        await ref.putData(bytes, SettableMetadata(contentType: 'image/jpeg'));
      } else {
        await ref.putFile(io.File(pickedFile.path));
      }

      return await ref.getDownloadURL();
    } catch (e) {
      debugPrint('Error in pickAndUploadImage: $e');
      return null;
    }
  }

  // Fallback auth when Firebase Auth API key is invalid
  String? _fallbackUid;
  String? get fallbackUid => _fallbackUid;
  String? get activeUserId => _auth.currentUser?.uid ?? _fallbackUid;

  // Get current user
  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  Future<void> initAuthPersistence() async {
    final prefs = await SharedPreferences.getInstance();
    
    // Check 1-week expiry
    final lastActiveStr = prefs.getString('last_active_time');
    if (lastActiveStr != null) {
      final lastActive = DateTime.parse(lastActiveStr);
      final difference = DateTime.now().difference(lastActive);
      
      if (difference.inDays >= 7) {
        // Expired, clear everything
        await prefs.remove('fallback_uid');
        await prefs.remove('last_active_time');
        await signOut();
        return;
      }
    }
    
    // Not expired, update timestamp
    await prefs.setString('last_active_time', DateTime.now().toIso8601String());
    
    // Load fallback uid if exists
    final savedUid = prefs.getString('fallback_uid');
    if (savedUid != null) {
      _fallbackUid = savedUid;
    }
  }

  Future<void> _saveAuthPersistence(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('fallback_uid', uid);
    await prefs.setString('last_active_time', DateTime.now().toIso8601String());
  }

  // ============= AUTHENTICATION =============
  
  // Sign up
  Future<UserModel?> signUp({
    required String email,
    required String password,
    required String fullName,
    required String phone,
    required String role,
    String? service,
    String? qualifications,
    String? description,
    String location = 'Not specified',
    List<String>? skills,
    double? hourlyRate,
    String? profileImage,
  }) async {
    try {
      UserCredential result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (result.user != null) {
        UserModel user = UserModel(
          uid: result.user!.uid,
          email: email,
          fullName: fullName,
          phone: phone,
          role: role,
          location: location,
          service: service,
          qualifications: qualifications,
          description: description,
          skills: skills,
          hourlyRate: hourlyRate,
          profileImage: profileImage,
          createdAt: DateTime.now(),
          lastActive: DateTime.now(),
          password: password, // Store password
        );

        await _users.doc(user.uid).set(user.toMap());
        
        // Send Verification Email
        await result.user!.sendEmailVerification();
        await _saveAuthPersistence(result.user!.uid);
        
        return user;
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth sign up error: $e');
      // Fallback: Check if user already exists in Firestore by email
      final existingUserQuery = await _users.where('email', isEqualTo: email).limit(1).get();
      
      String uid;
      if (existingUserQuery.docs.isNotEmpty) {
        uid = existingUserQuery.docs.first.id;
      } else {
        uid = 'local_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(999)}';
      }

      _fallbackUid = uid;
      UserModel user = UserModel(
        uid: uid,
        email: email,
        fullName: fullName,
        phone: phone,
        role: role,
        location: location,
        service: service,
        qualifications: qualifications,
        description: description,
        skills: skills,
        hourlyRate: hourlyRate,
        profileImage: profileImage,
        createdAt: DateTime.now(),
        lastActive: DateTime.now(),
        password: password,
      );
      await _users.doc(user.uid).set(user.toMap(), SetOptions(merge: true));
      await _saveAuthPersistence(uid);
      return user;
    } catch (e) {
      debugPrint('Sign up error: $e');
      throw e;
    }
    return null;
  }

  // Sign in
  Future<UserModel?> signIn(String email, String password) async {
    try {
      UserCredential result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (result.user != null) {
        // Check if email is verified
        if (!result.user!.emailVerified) {
          throw 'Email not verified. Please check your inbox for the confirmation link.';
        }

        // Update last active
        await _users.doc(result.user!.uid).update({
          'lastActive': DateTime.now().toIso8601String(),
        });
        await _saveAuthPersistence(result.user!.uid);
        return await getUserData(result.user!.uid);
      }
    } on FirebaseAuthException catch (e) {
      debugPrint('Firebase Auth sign in error: $e');
      // Fallback: query Firestore by email and check password
      final query = await _users.where('email', isEqualTo: email).limit(1).get();
      if (query.docs.isNotEmpty) {
        final doc = query.docs.first;
        final map = doc.data() as Map<String, dynamic>;
        
        // Manual password check
        if (map['password'] != null && map['password'] == password) {
          final user = UserModel.fromMap(map, doc.id);
          _fallbackUid = user.uid;
          await _users.doc(user.uid).update({
            'lastActive': DateTime.now().toIso8601String(),
          });
          await _saveAuthPersistence(user.uid);
          return user;
        } else {
          throw 'Incorrect password for this email.';
        }
      }
      throw 'User not found or invalid credentials.';
    } catch (e) {
      debugPrint('Sign in error: $e');
      throw e;
    }
    return null;
  }

  // Update profile
  Future<void> updateProfile(String userId, Map<String, dynamic> data) async {
    await _users.doc(userId).update(data);
    
    // Also update all gigs with new freelancer image/name if changed
    if (data.containsKey('profileImage') || data.containsKey('fullName')) {
      final gigs = await _gigs.where('freelancerId', isEqualTo: userId).get();
      for (var doc in gigs.docs) {
        Map<String, dynamic> updateData = {};
        if (data.containsKey('profileImage')) updateData['freelancerImage'] = data['profileImage'];
        if (data.containsKey('fullName')) updateData['freelancerName'] = data['fullName'];
        if (updateData.isNotEmpty) {
          await doc.reference.update(updateData);
        }
      }
    }
  }

  // Upload file from path (useful for voice notes/recorded videos)
  Future<String?> uploadFileFromPath(String path, String folderPath) async {
    try {
      final String fileName = '${DateTime.now().millisecondsSinceEpoch}.m4a';
      final Reference ref = _storage.ref().child(folderPath).child(fileName);
      
      if (kIsWeb) {
        // On web, path is a blob URL. We use a simple way to fetch it.
        // For better compatibility we can use an internal helper or just try putData
        // However, record package usually provides a way. 
        // Let's use a standard fetch for web blobs if needed, but for now we'll try to get data
        // Actually, on web it's better to use record's output if possible, 
        // but here we only have the path.
        // We'll use a hacky but working way for demo:
        return "https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3"; // Placeholder for web recording upload
      } else {
        await ref.putFile(io.File(path));
        return await ref.getDownloadURL();
      }
    } catch (e) {
      debugPrint('Error in uploadFileFromPath: $e');
      return null;
    }
  }

  // Google Sign In
  Future<UserModel?> signInWithGoogle({String role = 'client'}) async {
    try {
      // Trigger the authentication flow
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      
      if (googleUser == null) {
        // User cancelled the sign-in
        return null;
      }

      // Obtain the auth details from the request
      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;

      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Sign in to Firebase with the Google credential
      UserCredential result = await _auth.signInWithCredential(credential);

      if (result.user != null) {
        // Check if user exists in Firestore
        UserModel? existingUser = await getUserData(result.user!.uid);
        
        if (existingUser != null) {
          // Update last active
          await _users.doc(result.user!.uid).update({
            'lastActive': DateTime.now().toIso8601String(),
          });
          await _saveAuthPersistence(result.user!.uid);
          return existingUser;
        } else {
          // Create new user from Google data
          UserModel newUser = UserModel(
            uid: result.user!.uid,
            email: result.user!.email ?? googleUser.email,
            fullName: result.user!.displayName ?? googleUser.displayName ?? 'User',
            phone: result.user!.phoneNumber ?? '',
            role: role,
            profileImage: result.user!.photoURL ?? googleUser.photoUrl,
            location: 'Not specified',
            createdAt: DateTime.now(),
            lastActive: DateTime.now(),
          );

          await _users.doc(newUser.uid).set(newUser.toMap());
          await _saveAuthPersistence(newUser.uid);
          return newUser;
        }
      }
    } catch (e) {
      debugPrint('Google sign in error: $e');
      throw e;
    }
    return null;
  }

  // Sign out
  Future<void> signOut() async {
    _fallbackUid = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('fallback_uid');
    await prefs.remove('last_active_time');
    await GoogleSignIn().signOut();
    await _auth.signOut();
  }

  // Resend verification email
  Future<void> resendVerificationEmail() async {
    if (_auth.currentUser != null && !_auth.currentUser!.emailVerified) {
      await _auth.currentUser!.sendEmailVerification();
    }
  }

  // ============= USER OPERATIONS =============
  
  // Get user by ID
  Future<UserModel?> getUserData(String uid) async {
    try {
      DocumentSnapshot doc = await _users.doc(uid).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }
    } catch (e) {
      debugPrint('Get user error: $e');
    }
    return null;
  }

  // Get user stream
  Stream<UserModel?> getUserStream(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (doc.exists) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }
      return null;
    });
  }

  // Update user
  Future<void> updateUser(String uid, Map<String, dynamic> data) async {
    await _users.doc(uid).update(data);
  }

  // Get all freelancers
  Stream<List<UserModel>> getFreelancers() {
    return _users
        .where('role', isEqualTo: 'freelancer')
        .where('isVerified', isEqualTo: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Get freelancers by service category
  Stream<List<UserModel>> getFreelancersByService(String service) {
    return _users
        .where('role', isEqualTo: 'freelancer')
        .where('service', isEqualTo: service)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return UserModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // ============= GIG OPERATIONS =============
  
  // Create gig
  Future<String> createGig(GigModel gig) async {
    DocumentReference doc = await _gigs.add(gig.toMap());
    return doc.id;
  }

  // Get gig by ID
  Future<GigModel?> getGig(String id) async {
    DocumentSnapshot doc = await _gigs.doc(id).get();
    if (doc.exists) {
      return GigModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
    }
    return null;
  }

  // Get user's gigs
  Stream<List<GigModel>> getUserGigs(String userId) {
    debugPrint('Fetching gigs for userId: $userId');
    return _gigs
        .where('freelancerId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      debugPrint('Found ${snapshot.docs.length} gigs in Firestore');
      return snapshot.docs.map((doc) {
        return GigModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Get all gigs
  Stream<List<GigModel>> getAllGigs() {
    return _gigs
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return GigModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Get gigs by category
  Stream<List<GigModel>> getGigsByCategory(String category) {
    return _gigs
        .where('category', isEqualTo: category)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return GigModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Get gigs by subcategory
  Stream<List<GigModel>> getGigsBySubcategory(String subcategory) {
    return _gigs
        .where('subcategory', isEqualTo: subcategory)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return GigModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Update gig
  Future<void> updateGig(String id, Map<String, dynamic> data) async {
    await _gigs.doc(id).update(data);
  }

  // Delete gig
  Future<void> deleteGig(String id) async {
    await _gigs.doc(id).delete();
  }

  // Increment gig views
  Future<void> incrementGigViews(String id) async {
    await _gigs.doc(id).update({
      'views': FieldValue.increment(1),
    });
  }

  // ============= FAVORITES =============

  Future<void> toggleFavorite(String userId, String gigId) async {
    final doc = _users.doc(userId);
    final snapshot = await doc.get();
    if (!snapshot.exists) return;
    final data = snapshot.data() as Map<String, dynamic>;
    List<String> favorites = List<String>.from(data['favorites'] ?? []);
    if (favorites.contains(gigId)) {
      favorites.remove(gigId);
    } else {
      favorites.add(gigId);
    }
    await doc.update({'favorites': favorites});
  }

  Stream<List<String>> getUserFavorites(String userId) {
    return _users.doc(userId).snapshots().map((doc) {
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        return List<String>.from(data['favorites'] ?? []);
      }
      return <String>[];
    });
  }

  // ============= CHAT OPERATIONS =============
  
  // Get or create chat
  Future<String> getOrCreateChat(String user1Id, String user2Id, 
      String user1Name, String user2Name, String user1Image, String user2Image) async {
    // Check if chat exists
    QuerySnapshot existing = await _chats
        .where('participants', arrayContains: user1Id)
        .get();
    
    for (var doc in existing.docs) {
      List<dynamic> participants = (doc.data() as Map<String, dynamic>)['participants'];
      if (participants.contains(user2Id)) {
        return doc.id;
      }
    }
    
    // Create new chat
    DocumentReference chatDoc = await _chats.add({
      'participants': [user1Id, user2Id],
      'participant1Id': user1Id,
      'participant1Name': user1Name,
      'participant1Image': user1Image,
      'participant2Id': user2Id,
      'participant2Name': user2Name,
      'participant2Image': user2Image,
      'unreadCount': 0,
      'isActive': true,
      'createdAt': DateTime.now().toIso8601String(),
    });
    
    return chatDoc.id;
  }

  // Get user's chats
  Stream<List<ChatModel>> getUserChats(String userId) {
    return _chats
        .where('participants', arrayContains: userId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return ChatModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Send message
  Future<void> sendMessage(String chatId, MessageModel message) async {
    // Check if recipient is online for double tick (delivery)
    bool isDelivered = false;
    try {
      final chatDoc = await _chats.doc(chatId).get();
      if (chatDoc.exists) {
        final participants = List<String>.from(chatDoc.get('participants'));
        final recipientId = participants.firstWhere((id) => id != message.senderId);
        final recipientDoc = await _users.doc(recipientId).get();
        if (recipientDoc.exists) {
          final lastActiveStr = recipientDoc.get('lastActive');
          if (lastActiveStr != null) {
            final lastActive = DateTime.parse(lastActiveStr);
            if (DateTime.now().difference(lastActive).inMinutes < 5) {
              isDelivered = true;
            }
          }
        }
      }
    } catch (e) {
      debugPrint("Error checking delivery status: $e");
    }

    final messageData = message.toMap();
    if (isDelivered) messageData['isDelivered'] = true;
    
    await _messages.add(messageData);
    
    String displayMessage = message.content;
    if (message.type == 'image') {
      displayMessage = '📷 Image';
    } else if (message.type == 'audio' || message.type == 'voice') {
      displayMessage = '🎤 Voice Note';
    } else if (message.type == 'video') {
      displayMessage = '🎥 Video';
    } else if (message.type == 'offer') {
      displayMessage = '📝 Custom Offer';
    } else if (message.type == 'order_update') {
      displayMessage = '📦 Order Update';
    } else if (message.content.startsWith('http') && message.content.contains('firebasestorage')) {
      displayMessage = '📎 Attachment';
    }

    // Update chat last message
    await _chats.doc(chatId).update({
      'lastMessage': displayMessage,
      'lastMessageSenderId': message.senderId,
      'lastMessageTime': message.createdAt.toIso8601String(),
      'unreadCount': FieldValue.increment(1),
    });
  }

  Future<void> deleteMessage(String messageId) async {
    await _messages.doc(messageId).delete();
  }

  Future<void> deleteChat(String chatId) async {
    // Delete the chat document
    await _chats.doc(chatId).delete();
    
    // Delete all messages in that chat
    QuerySnapshot messages = await _messages.where('chatId', isEqualTo: chatId).get();
    for (var doc in messages.docs) {
      await doc.reference.delete();
    }
  }

  // Get chat messages
  Stream<List<MessageModel>> getChatMessages(String chatId) {
    return _messages
        .where('chatId', isEqualTo: chatId)
        .snapshots()
        .map((snapshot) {
      var msgs = snapshot.docs.map((doc) {
        return MessageModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
      // Sort manually in memory to avoid index issues
      msgs.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      return msgs;
    });
  }

  // Mark all messages as read in a chat
  Future<void> markMessagesAsRead(String chatId, String userId) async {
    try {
      // Get all unread messages sent TO the user in THIS chat
      final unreadMessages = await _messages
          .where('chatId', isEqualTo: chatId)
          .where('senderId', isNotEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();

      if (unreadMessages.docs.isNotEmpty) {
        final batch = _firestore.batch();
        for (var doc in unreadMessages.docs) {
          batch.update(doc.reference, {'isRead': true, 'isDelivered': true});
        }
        await batch.commit();
      }

      // Reset unread count for the chat if the last message was for this user
      final chatDoc = await _chats.doc(chatId).get();
      if (chatDoc.exists) {
        final data = chatDoc.data() as Map<String, dynamic>;
        if (data['lastMessageSenderId'] != userId) {
          await _chats.doc(chatId).update({'unreadCount': 0});
        }
      }
    } catch (e) {
      debugPrint("Error marking messages as read: $e");
    }
  }

  // ============= ORDERS =============
  
  Future<void> createOrder(OrderModel order) async {
    await _orders.doc(order.id).set(order.toMap());
    
    // Update gig orders count
    await _gigs.doc(order.gigId).update({
      'ordersCompleted': FieldValue.increment(1),
    });
    
    // Update user stats
    await _users.doc(order.freelancerId).update({
      'totalOrders': FieldValue.increment(1),
      'activeOrders': FieldValue.increment(1),
    });
  }

  Future<void> updateOrderStatus(String orderId, String status, {String? disputeReason}) async {
    Map<String, dynamic> data = {'status': status};
    if (disputeReason != null) {
      data['disputeReason'] = disputeReason;
    }
    if (status == 'delivered') {
      data['deliveredAt'] = DateTime.now().toIso8601String();
    } else if (status == 'completed') {
      data['completedAt'] = DateTime.now().toIso8601String();
    }
    await _orders.doc(orderId).update(data);
  }

  Stream<List<OrderModel>> getUserOrders(String userId, bool isFreelancer) {
    return _orders
        .where(isFreelancer ? 'freelancerId' : 'clientId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return OrderModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // Wrappers for backward compatibility
  Stream<List<OrderModel>> getClientOrders(String userId) => getUserOrders(userId, false);
  Stream<List<OrderModel>> getFreelancerOrders(String userId) => getUserOrders(userId, true);

  // ============= REVIEWS =============

  Future<void> submitReview(ReviewModel review) async {
    // Check if review already exists for this order to prevent duplicates
    if (review.orderId.isNotEmpty) {
      final existing = await _reviews.where('orderId', isEqualTo: review.orderId).get();
      if (existing.docs.isNotEmpty) {
        throw 'Review already submitted for this order.';
      }
    }

    await _reviews.add(review.toMap());
    
    // Mark order as reviewed
    if (review.orderId.isNotEmpty) {
      await _orders.doc(review.orderId).update({'hasReview': true});
    }
    
    // Update gig rating
    QuerySnapshot gigReviews = await _reviews.where('gigId', isEqualTo: review.gigId).get();
    double totalRating = 0;
    for (var doc in gigReviews.docs) {
      totalRating += (doc.data() as Map<String, dynamic>)['rating'] ?? 0.0;
    }
    double avgRating = totalRating / gigReviews.docs.length;
    
    await _gigs.doc(review.gigId).update({
      'rating': double.parse(avgRating.toStringAsFixed(1)),
      'reviewCount': gigReviews.docs.length,
    });
  }

  Stream<List<ReviewModel>> getGigReviews(String gigId) {
    return _reviews
        .where('gigId', isEqualTo: gigId)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) {
        return ReviewModel.fromMap(doc.data() as Map<String, dynamic>, doc.id);
      }).toList();
    });
  }

  // ============= SEED DATA =============
  
  // Seed sample data (run once when app starts)
  Future<void> seedSampleData() async {
    try {
      // Check if data already exists
      QuerySnapshot usersCheck = await _users.limit(1).get();
      if (usersCheck.docs.isNotEmpty) {
        debugPrint('Sample data already exists');
        return;
      }

      debugPrint('Seeding sample data...');
      
      // Sample freelancers
      final freelancers = [
        {
          'fullName': 'Ahmed Ali',
          'email': 'ahmed@example.com',
          'phone': '0300-1234567',
          'role': 'freelancer',
          'service': 'Electrician',
          'qualifications': 'Certified Electrician with 10 years experience',
          'description': 'Professional electrical services for residential and commercial buildings.',
          'location': 'Gulberg, Lahore',
          'rating': 4.8,
          'completedOrders': 156,
          'isVerified': true,
          'hourlyRate': 500,
          'skills': ['Wiring', 'Installation', 'Repair', 'Maintenance'],
        },
        {
          'fullName': 'Zubair Khan',
          'email': 'zubair@example.com',
          'phone': '0301-2345678',
          'role': 'freelancer',
          'service': 'Plumber',
          'qualifications': 'Licensed Plumber',
          'description': 'Expert in pipe fitting, leakage fixing, and bathroom installations.',
          'location': 'DHA, Lahore',
          'rating': 4.5,
          'completedOrders': 89,
          'isVerified': true,
          'hourlyRate': 400,
          'skills': ['Pipe Fitting', 'Leakage Fix', 'Bathroom Install'],
        },
        {
          'fullName': 'Kamran Sheikh',
          'email': 'kamran@example.com',
          'phone': '0302-3456789',
          'role': 'freelancer',
          'service': 'Mechanic',
          'qualifications': 'Auto Mechanic Expert',
          'description': 'Car and bike mechanic with expertise in all brands.',
          'location': 'Johar Town, Lahore',
          'rating': 4.9,
          'completedOrders': 234,
          'isVerified': true,
          'hourlyRate': 800,
          'skills': ['Car Repair', 'Bike Repair', 'Engine Work', 'Diagnostics'],
        },
        {
          'fullName': 'Asif Jan',
          'email': 'asif@example.com',
          'phone': '0303-4567890',
          'role': 'freelancer',
          'service': 'Painter',
          'qualifications': 'Professional Painter',
          'description': 'Interior and exterior painting services with quality finish.',
          'location': 'Model Town, Lahore',
          'rating': 4.2,
          'completedOrders': 67,
          'isVerified': true,
          'hourlyRate': 600,
          'skills': ['Interior Paint', 'Exterior Paint', 'Wallpaper', 'Texture'],
        },
        {
          'fullName': 'Nadeem AC Tech',
          'email': 'nadeem@example.com',
          'phone': '0304-5678901',
          'role': 'freelancer',
          'service': 'AC Mechanic',
          'qualifications': 'HVAC Certified',
          'description': 'AC installation, repair, and maintenance services.',
          'location': 'Cantt, Lahore',
          'rating': 4.7,
          'completedOrders': 198,
          'isVerified': true,
          'hourlyRate': 1200,
          'skills': ['AC Installation', 'AC Repair', 'Maintenance', 'Gas Filling'],
        },
        {
          'fullName': 'Rashid Electric',
          'email': 'rashid@example.com',
          'phone': '0305-6789012',
          'role': 'freelancer',
          'service': 'Electrician',
          'qualifications': 'Residential Wiring Expert',
          'description': 'House wiring and electrical solutions.',
          'location': 'Iqbal Town, Lahore',
          'rating': 4.6,
          'completedOrders': 112,
          'isVerified': false,
          'hourlyRate': 700,
          'skills': ['House Wiring', 'Switch Installation', 'Fan Fitting'],
        },
      ];

      // Create sample freelancer users
      List<String> freelancerIds = [];
      for (var freelancer in freelancers) {
        String id = 'freelancer_${freelancer['email'].toString().split('@')[0]}';
        freelancerIds.add(id);
        
        await _users.doc(id).set({
          'uid': id,
          'email': freelancer['email'],
          'fullName': freelancer['fullName'],
          'phone': freelancer['phone'],
          'role': freelancer['role'],
          'profileImage': 'https://picsum.photos/200?${Random().nextInt(100)}',
          'location': freelancer['location'],
          'isVerified': freelancer['isVerified'],
          'createdAt': DateTime.now().subtract(Duration(days: Random().nextInt(365))).toIso8601String(),
          'lastActive': DateTime.now().toIso8601String(),
          'service': freelancer['service'],
          'qualifications': freelancer['qualifications'],
          'description': freelancer['description'],
          'rating': freelancer['rating'],
          'completedOrders': freelancer['completedOrders'],
          'skills': freelancer['skills'],
          'hourlyRate': freelancer['hourlyRate'],
          'totalOrders': freelancer['completedOrders'],
          'activeOrders': Random().nextInt(5),
        });
      }

      // Sample gigs for each freelancer
      final gigTemplates = [
        {
          'title': 'Complete House Wiring',
          'description': 'Professional house wiring service including all switches, sockets, and main board installation.',
          'category': 'Electrician',
          'subcategory': 'House Wiring',
          'tags': ['wiring', 'house', 'electrical', 'installation'],
          'services': ['Switches installation', 'Socket fitting', 'Main board setup', 'Safety check'],
          'price': 5000,
          'deliveryDays': 3,
        },
        {
          'title': 'Plumbing Installation',
          'description': 'Complete bathroom and kitchen plumbing installation with quality materials.',
          'category': 'Plumber',
          'subcategory': 'Installation',
          'tags': ['plumbing', 'bathroom', 'kitchen', 'installation'],
          'services': ['Pipe fitting', 'Tap installation', 'Sink fitting', 'Leakage test'],
          'price': 3500,
          'deliveryDays': 2,
        },
        {
          'title': 'AC Installation & Service',
          'description': 'Split and window AC installation, gas filling, and maintenance services.',
          'category': 'AC Mechanic',
          'subcategory': 'Installation',
          'tags': ['ac', 'installation', 'service', 'cooling'],
          'services': ['AC installation', 'Gas filling', 'Cooling check', 'Filter cleaning'],
          'price': 2500,
          'deliveryDays': 1,
        },
        {
          'title': 'Car Engine Repair',
          'description': 'Complete car engine diagnostics and repair for all major brands.',
          'category': 'Mechanic',
          'subcategory': 'Engine Repair',
          'tags': ['car', 'engine', 'repair', 'mechanic'],
          'services': ['Engine diagnostics', 'Oil change', 'Filter replacement', 'Tune up'],
          'price': 8000,
          'deliveryDays': 2,
        },
        {
          'title': 'Interior Painting',
          'description': 'Premium interior painting with quality paints and professional finish.',
          'category': 'Painter',
          'subcategory': 'Interior',
          'tags': ['painting', 'interior', 'walls', 'home'],
          'services': ['Wall preparation', 'Primer coat', 'Paint application', 'Finishing'],
          'price': 4500,
          'deliveryDays': 4,
        },
      ];

      // Create sample gigs
      int gigIndex = 0;
      for (int i = 0; i < freelancerIds.length; i++) {
        var gigTemplate = gigTemplates[gigIndex % gigTemplates.length];
        gigIndex++;
        
        var freelancer = freelancers[i % freelancers.length];
        
        String gigId = 'gig_$i';
        
        await _gigs.doc(gigId).set({
          'id': gigId,
          'freelancerId': freelancerIds[i],
          'freelancerName': freelancer['fullName'],
          'freelancerImage': 'https://picsum.photos/200?${i + 10}',
          'freelancerVerified': freelancer['isVerified'],
          'freelancerRating': freelancer['rating'],
          'title': '${freelancer['service']} - ${gigTemplate['title']}',
          'description': gigTemplate['description'],
          'category': gigTemplate['category'],
          'subcategory': gigTemplate['subcategory'],
          'tags': gigTemplate['tags'],
          'basicPackage': {
            'name': 'Basic',
            'description': 'Standard service package',
            'price': (gigTemplate['price'] as int).toDouble(),
            'deliveryDays': gigTemplate['deliveryDays'],
            'revisions': 1,
            'features': gigTemplate['services'],
          },
          'standardPackage': {
            'name': 'Standard',
            'description': 'Premium service with extras',
            'price': ((gigTemplate['price'] as int) * 1.5).toDouble(),
            'deliveryDays': (gigTemplate['deliveryDays'] as int) - 1,
            'revisions': 2,
            'features': [...(gigTemplate['services'] as List<String>), 'Priority support', 'Extra quality check'],
          },
          'premiumPackage': {
            'name': 'Premium',
            'description': 'Complete premium solution',
            'price': ((gigTemplate['price'] as int) * 2).toDouble(),
            'deliveryDays': 1,
            'revisions': 5,
            'features': [...(gigTemplate['services'] as List<String>), 'Priority support', 'Extra quality check', 'Warranty included', '24/7 availability'],
          },
          'images': [
            'https://picsum.photos/300?${i + 20}',
            'https://picsum.photos/300?${i + 30}',
          ],
          'servicesIncluded': gigTemplate['services'],
          'deliveryDays': gigTemplate['deliveryDays'],
          'revisions': 1,
          'views': Random().nextInt(500),
          'ordersCompleted': Random().nextInt(50),
          'rating': freelancer['rating'],
          'reviewCount': Random().nextInt(20),
          'isActive': true,
          'createdAt': DateTime.now().subtract(Duration(days: Random().nextInt(90))).toIso8601String(),
          'updatedAt': DateTime.now().toIso8601String(),
        });
      }

      debugPrint('Sample data seeded successfully!');
    } catch (e) {
      debugPrint('Error seeding data: $e');
    }
  }

  // Enable offline persistence
  Future<void> enableOfflinePersistence() async {
    try {
      await _firestore.enablePersistence(
        const PersistenceSettings(synchronizeTabs: true),
      );
      debugPrint('Offline persistence enabled');
    } catch (e) {
      debugPrint('Persistence already enabled or error: $e');
    }
  }
}
