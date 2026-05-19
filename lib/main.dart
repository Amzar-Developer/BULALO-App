import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'services/firebase_service.dart';
import 'models/models.dart';
import 'pages/auth_pages.dart';
import 'pages/order_pages.dart';
import 'pages/ai_agent_screen.dart';
import 'models/user_model.dart';
import 'models/gig_model.dart';
import 'models/chat_model.dart';
import 'models/order_model.dart';
import 'models/review_model.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:audioplayers/audioplayers.dart';
import 'dart:io' as io;

Map<String, dynamic> gigToProviderMap(GigModel gig) {
  return {
    "id": gig.id,
    "freelancerId": gig.freelancerId,
    "title": gig.title,
    "name": gig.freelancerName,
    "service": gig.category,
    "price": gig.basicPackage.price.toStringAsFixed(0),
    "rating": gig.rating.toString(),
    "reviewCount": gig.reviewCount,
    "verified": gig.freelancerVerified,
    "image": gig.images.isNotEmpty ? gig.images.first : "https://picsum.photos/200",
    "profileImage": gig.freelancerImage,
    "phone": "Contact for details",
    "description": gig.description,
  };
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize Firebase with Web options
  await Firebase.initializeApp(
    options: FirebaseOptions(
      apiKey: "AIzaSyCmffEmIbc0p3RyFKHLeOrtZa8SiIfea_8",
      authDomain: "bulalo-bf222.firebaseapp.com",
      projectId: "bulalo-bf222",
      storageBucket: "bulalo-bf222.firebasestorage.app",
      messagingSenderId: "246542067942",
      appId: "1:246542067942:android:5b80d3af2787913237327",
    ),
  );
  
  // Enable offline persistence
  await FirebaseService().enableOfflinePersistence();
  
  // Seed sample data if needed (run once)
  await FirebaseService().seedSampleData();
  
  runApp(BulaloApp());
}

class BulaloApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'BULALO',
      theme: ThemeData(
        primaryColor: Color(0xFF002F34),
        scaffoldBackgroundColor: Color(0xFFF2F4F5),
        fontFamily: 'Roboto',
        appBarTheme: AppBarTheme(
          elevation: 0,
          backgroundColor: Colors.white,
          iconTheme: IconThemeData(color: Color(0xFF002F34)),
        ),
      ),
      home: MainNavigation(),
    );
  }
}

class MainNavigation extends StatefulWidget {
  @override
  _MainNavigationState createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;
  bool _isProviderMode = false;
  String _currentLocation = "Gulberg, Lahore";
  
  // Firebase Service
  final FirebaseService _firebaseService = FirebaseService();
  
  // User Data
  UserModel? _currentUser;
  
  // Streams
  Stream<UserModel?>? _userStream;
  Stream<List<GigModel>>? _gigsStream;
  Stream<List<OrderModel>>? _ordersStream;
  Stream<List<ChatModel>>? _chatsStream;

  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  Future<void> _initializeApp() async {
    await _firebaseService.initAuthPersistence();
    _initializeAuthListener();
    
    if (_firebaseService.activeUserId != null && _firebaseService.currentUser == null) {
      _loadUserData(_firebaseService.activeUserId!);
    }
  }

  void _initializeAuthListener() {
    _firebaseService.authStateChanges.listen((user) {
      if (user != null) {
        _loadUserData(user.uid);
      } else {
        setState(() {
          _currentUser = null;
          _isProviderMode = false;
        });
      }
    });
  }

  void _loadUserData(String uid) {
    _userStream = _firebaseService.getUserStream(uid);
    _userStream?.listen((user) {
      if (user != null) {
        setState(() {
          _currentUser = user;
          _isProviderMode = user.isFreelancer;
          _currentLocation = user.location;
          
          // Initialize other streams inside setState
          if (user.isFreelancer) {
            _gigsStream = _firebaseService.getUserGigs(uid);
            _ordersStream = _firebaseService.getFreelancerOrders(uid);
          } else {
            _ordersStream = _firebaseService.getClientOrders(uid);
          }
          _chatsStream = _firebaseService.getUserChats(uid);
        });
      }
    });
  }

  Future<void> _signUp(Map<String, dynamic> data) async {
    // Handle login success from AuthPage (fallback auth case)
    if (data['user'] is UserModel) {
      final user = data['user'] as UserModel;
      setState(() {
        _currentUser = user;
        _isProviderMode = user.isFreelancer;
        _currentLocation = user.location;

        if (user.isFreelancer) {
          _gigsStream = _firebaseService.getUserGigs(user.uid);
          _ordersStream = _firebaseService.getFreelancerOrders(user.uid);
        } else {
          _ordersStream = _firebaseService.getClientOrders(user.uid);
        }
        _chatsStream = _firebaseService.getUserChats(user.uid);
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Welcome back, ${user.fullName}! 👋"), backgroundColor: Colors.green),
      );
      return;
    }

    try {
      UserModel? user = await _firebaseService.signUp(
        email: data['email'],
        password: data['password'] ?? 'password123',
        fullName: data['fullName'],
        phone: data['phone'],
        role: data['role'] == 'Freelancer' ? 'freelancer' : 'client',
        service: data['service'],
        qualifications: data['qualifications'],
        description: data['description'],
        location: data['location'],
        skills: data['skills']?.toString().split(',').map((s) => s.trim()).toList(),
        hourlyRate: double.tryParse(data['hourlyRate']?.toString() ?? '0'),
        profileImage: data['profileImage'],
      );

      if (user != null) {
        setState(() {
          _currentUser = user;
          _isProviderMode = user.isFreelancer;
          _currentLocation = user.location;
        });

        // Initialize streams for the new user
        if (user.isFreelancer) {
          _gigsStream = _firebaseService.getUserGigs(user.uid);
          _ordersStream = _firebaseService.getFreelancerOrders(user.uid);
        } else {
          _ordersStream = _firebaseService.getClientOrders(user.uid);
        }
        _chatsStream = _firebaseService.getUserChats(user.uid);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Account created successfully! 🎉"), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _signIn(String email, String password) async {
    try {
      UserModel? user = await _firebaseService.signIn(email, password);
      if (user != null) {
        setState(() {
          _currentUser = user;
          _isProviderMode = user.isFreelancer;
          _currentLocation = user.location;
        });

        // Initialize streams for the logged-in user
        if (user.isFreelancer) {
          _gigsStream = _firebaseService.getUserGigs(user.uid);
          _ordersStream = _firebaseService.getFreelancerOrders(user.uid);
        } else {
          _ordersStream = _firebaseService.getClientOrders(user.uid);
        }
        _chatsStream = _firebaseService.getUserChats(user.uid);

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Welcome back, ${user.fullName}! 👋"), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Login Error: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _createGig(Map<String, dynamic> gigData) async {
    if (_currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: User not logged in!"), backgroundColor: Colors.red),
      );
      return;
    }
    
    // Check if we are in provider mode, regardless of the stored role
    if (!_isProviderMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: You must be in Freelancer Mode to create a gig!"), backgroundColor: Colors.red),
      );
      return;
    }
    
    try {
      PackageModel basicPackage = PackageModel(
        name: 'Basic',
        description: 'Standard service package',
        price: double.tryParse(gigData['price']?.toString() ?? '0') ?? 0,
        deliveryDays: int.tryParse(gigData['deliveryDays']?.toString() ?? '1') ?? 1,
        features: gigData['services']?.toString().split('\n') ?? [],
      );

      GigModel gig = GigModel(
        id: '', // Will be generated by Firestore
        freelancerId: _currentUser!.uid,
        freelancerName: _currentUser!.fullName,
        freelancerImage: _currentUser!.profileImage ?? 'https://picsum.photos/200',
        freelancerVerified: _currentUser!.isVerified,
        freelancerRating: _currentUser!.rating,
        title: gigData['title'],
        description: gigData['description'],
        category: gigData['category'],
        subcategory: gigData['category'],
        tags: List<String>.from(gigData['keywords'] ?? []),
        basicPackage: basicPackage,
        images: List<String>.from(gigData['images'] ?? []),
        servicesIncluded: gigData['services']?.toString().split('\n') ?? [],
        deliveryDays: int.tryParse(gigData['deliveryDays']?.toString() ?? '1') ?? 1,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      debugPrint('Creating gig for freelancerId: ${_currentUser!.uid}');
      String gigId = await _firebaseService.createGig(gig);
      debugPrint('Gig created with ID: $gigId');
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text("Gig published successfully!"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error creating gig: $e"), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _verifyUser() async {
    if (_currentUser != null) {
      await _firebaseService.updateUser(_currentUser!.uid, {'isVerified': true});
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("You are now Verified! ✅"), backgroundColor: Colors.green),
      );
    }
  }

  void _toggleProviderMode(bool value) {
    setState(() {
      _isProviderMode = value;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isProviderMode ? "Switched to Freelancer Mode" : "Switched to Client Mode"),
        backgroundColor: _isProviderMode ? Colors.green : Colors.blue,
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _handleLogout() async {
    await _firebaseService.signOut();
    setState(() {
      _currentUser = null;
      _isProviderMode = false;
      _currentIndex = 0;
      _gigsStream = null;
      _ordersStream = null;
      _chatsStream = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text("Logged out successfully"), backgroundColor: Colors.green),
    );
  }

  void _openLocationPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => LocationPickerSheet(
        onLocationSelected: (newLoc) {
          setState(() => _currentLocation = newLoc);
        },
      ),
    );
  }

  void _showRoleSelection() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("How would you like to continue?", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
            SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: _roleCard(
                    icon: Icons.person_search,
                    title: "As Client",
                    subtitle: "I want to hire services",
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (context) => CreateAccountPage(
                        role: 'client',
                        onComplete: (data) => _signUp(data),
                      )));
                    },
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: _roleCard(
                    icon: Icons.handyman,
                    title: "As Freelancer",
                    subtitle: "I want to sell services",
                    onTap: () {
                      Navigator.pop(context);
                      Navigator.push(context, MaterialPageRoute(builder: (context) => CreateAccountPage(
                        role: 'freelancer',
                        onComplete: (data) => _signUp(data),
                      )));
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _roleCard({required IconData icon, required String title, required String subtitle, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: Color(0xFF002F34)),
            SizedBox(height: 12),
            Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            SizedBox(height: 4),
            Text(subtitle, textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.grey)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Widget currentBody;
    switch (_currentIndex) {
      case 0:
        currentBody = _isProviderMode 
          ? ProviderDashboard(
              onCreateGig: () => Navigator.push(context, MaterialPageRoute(builder: (context) => CreateGigPage(
                onComplete: _createGig,
              ))),
            ) 
          : ClientHome();
        break;
      case 1:
        currentBody = ChatsPage();
        break;
      case 2:
        currentBody = _currentUser == null 
          ? Center(child: Text("Please login to view orders")) 
          : OrdersPage(userId: _currentUser!.uid, isFreelancer: _isProviderMode);
        break;
      case 3:
        currentBody = AccountPage(
          profile: _currentUser,
          isProviderMode: _isProviderMode,
          onToggleMode: _toggleProviderMode,
          onLogout: _handleLogout,
          onVerifyRequested: () {
            showDialog(
              context: context,
              builder: (context) => VerificationPaymentDialog(
                onSuccess: () {
                  _verifyUser();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Payment Successful! You are now Verified ✅"),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
              ),
            );
          },
        );
        break;
      default:
        currentBody = ClientHome();
    }

    return Scaffold(
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: Duration(milliseconds: 300),
            child: currentBody,
          ),
          // Login Button at top right
          if (_currentUser == null)
            Positioned(
              top: 40,
              right: 16,
              child: Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => AuthPage(role: 'client', isLogin: true, onComplete: _signUp))),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.login, size: 18, color: Color(0xFF002F34)),
                        SizedBox(width: 6),
                        Text(
                          "Login",
                          style: TextStyle(
                            color: Color(0xFF002F34),
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          // AI Corner Trigger Button
          Positioned(
            bottom: 15,
            right: 16,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(28),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF8B5CF6), Color(0xFFEC4899)],
                  ),
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0xFF8B5CF6).withOpacity(0.4),
                      blurRadius: 10,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: InkWell(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => AIAgentScreen(
                          currentUser: _currentUser,
                          activeLocation: _currentLocation,
                        ),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(28),
                  child: Container(
                    padding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.rocket_launch, color: Colors.white, size: 20),
                        SizedBox(width: 6),
                        Text(
                          "AI",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: BottomAppBar(
        elevation: 20,
        shape: CircularNotchedRectangle(),
        notchMargin: 8,
        child: Container(
          height: 65,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(Icons.home_filled, "Home", 0),
              _buildNavItem(Icons.chat_bubble_outline, "Chats", 1),
              SizedBox(width: 40),
              _buildNavItem(Icons.assignment_outlined, "Orders", 2),
              _buildNavItem(Icons.person_outline, "Account", 3),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        onPressed: _showRoleSelection,
        backgroundColor: Color(0xFF002F34),
        elevation: 4,
        child: Icon(Icons.add, color: Colors.white, size: 30),
      ),
    );
  }

  Widget _buildNavItem(IconData icon, String label, int index) {
    bool isSelected = _currentIndex == index;
    return InkWell(
      onTap: () => setState(() => _currentIndex = index),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: isSelected ? Color(0xFF002F34) : Colors.grey[600], size: 26),
          Text(label, style: TextStyle(color: isSelected ? Color(0xFF002F34) : Colors.grey[600], fontSize: 10, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }
}

class ClientHome extends StatefulWidget {
  @override
  _ClientHomeState createState() => _ClientHomeState();
}

class _ClientHomeState extends State<ClientHome> {
  final FirebaseService _firebaseService = FirebaseService();
  String _searchQuery = "";
  final TextEditingController _searchController = TextEditingController();

  final List<Map<String, dynamic>> staticProviders = [
    {"id": "p1", "name": "Ahmed Ali", "service": "Electrician", "price": "500", "rating": "4.8", "verified": true, "image": "https://picsum.photos/200?1", "phone": "03001234567", "description": "Professional electrician with 10+ years experience. Expert in wiring, circuits, and electrical repairs."},
    {"id": "p2", "name": "Zubair Khan", "service": "Plumber", "price": "400", "rating": "4.5", "verified": false, "image": "https://picsum.photos/200?2", "phone": "03011234567", "description": "Experienced plumber specializing in pipe fitting, leak repairs, and bathroom installations."},
    {"id": "p3", "name": "Kamran Sheikh", "service": "Mechanic", "price": "800", "rating": "4.9", "verified": true, "image": "https://picsum.photos/200?3", "phone": "03021234567", "description": "Certified auto mechanic. Expert in engine repairs, diagnostics, and vehicle maintenance."},
    {"id": "p4", "name": "Asif Jan", "service": "Painter", "price": "600", "rating": "4.2", "verified": true, "image": "https://picsum.photos/200?4", "phone": "03031234567", "description": "Skilled painter for interior and exterior work. Quality finishes at affordable rates."},
  ];

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          expandedHeight: 120,
          backgroundColor: Colors.white,
          flexibleSpace: FlexibleSpaceBar(
            background: Column(
              children: [
                SizedBox(height: 40),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: InkWell(
                    onTap: (context.findAncestorStateOfType<_MainNavigationState>())?._openLocationPicker,
                    child: Row(
                      children: [
                        Icon(Icons.location_on, color: Color(0xFF002F34), size: 20),
                        SizedBox(width: 8),
                        Text(
                          (context.findAncestorStateOfType<_MainNavigationState>())?._currentLocation ?? "Select Location",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        Icon(Icons.keyboard_arrow_down, color: Color(0xFF002F34)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(60),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
                  decoration: InputDecoration(
                    hintText: "Find Electricians, Plumbers and more...",
                    prefixIcon: Icon(Icons.search, color: Colors.grey),
                    suffixIcon: _searchQuery.isNotEmpty ? IconButton(icon: Icon(Icons.clear), onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = "");
                    }) : null,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Categories", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                    InkWell(
                      onTap: () {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => AllCategoriesPage()));
                      },
                      child: Text("See all", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold, decoration: TextDecoration.underline)),
                    ),
                  ],
                ),
                SizedBox(height: 15),
                Container(
                  height: 110,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      CategoryItem(icon: Icons.water_drop, label: "Plumber", subCats: ["Pipe Leakages", "Tap Repair", "Washroom Fitting", "Kitchen Fitting"]),
                      CategoryItem(icon: Icons.flash_on, label: "Electrician", subCats: ["House Wiring", "Switchboards", "Fan Repair", "Appliance Repair"]),
                      CategoryItem(icon: Icons.handyman, label: "Carpenter", subCats: ["Furniture Repair", "Door Fixing", "New Furniture", "Wood Polishing"]),
                      CategoryItem(icon: Icons.format_paint, label: "Painter", subCats: ["Wall Paint", "Furniture Polish", "Exterior Paint", "Texture"]),
                      CategoryItem(icon: Icons.face, label: "Beautician", subCats: ["Bridal Makeup", "Party Makeup", "Facial", "Hair Styling", "Nail Art"]),
                      CategoryItem(icon: Icons.school, label: "Tutors", subCats: ["Quran Tutor", "Home Tutor", "English Speaking", "IELTS/PTE", "Math & Physics"]),
                      CategoryItem(icon: Icons.handyman, label: "Mechanics", subCats: ["Car Mechanic", "Bike Mechanic", "Water Motor Mechanic", "Electric Motor", "Generator Mechanic"]),
                      CategoryItem(icon: Icons.ac_unit, label: "AC & Appliances", subCats: ["AC Service", "Fridge Repair", "Washing Machine", "Microwave"]),
                      CategoryItem(icon: Icons.cleaning_services, label: "Cleaning", subCats: ["Home Deep Cleaning", "Carpet Wash", "Sofa Cleaning", "Pest Control"]),
                      CategoryItem(icon: Icons.code, label: "Website & App Dev", subCats: ["WordPress", "Flutter Apps", "Web Development", "E-commerce"]),
                      CategoryItem(icon: Icons.brush, label: "Graphics Design", subCats: ["YouTube Thumbnails", "Social Media", "Logo Design", "Canva"]),
                      CategoryItem(icon: Icons.trending_up, label: "Digital Marketing", subCats: ["SEO", "Social Media", "Facebook Ads", "Google Ads"]),
                      CategoryItem(icon: Icons.video_library, label: "Video & Content", subCats: ["Video Editing", "CapCut", "Reels", "Voice Over"]),
                      CategoryItem(icon: Icons.camera_alt, label: "Photography", subCats: ["Event Photography", "Wedding Vlogs", "Birthday", "Portrait"]),
                      CategoryItem(icon: Icons.cut, label: "Tailoring", subCats: ["Custom Stitching", "Alteration", "Designer Dresses", "Embroidery"]),
                      CategoryItem(icon: Icons.delivery_dining, label: "Delivery", subCats: ["Parcel Delivery", "Documents", "Heavy Items", "Same Day"]),
                      CategoryItem(icon: Icons.construction, label: "Labour (Mazdoor)", subCats: ["General Construction", "Labour"]),
                      CategoryItem(icon: Icons.home_repair_service, label: "Mason (Mistry)", subCats: ["Brick Mason", "Plaster"]),
                    ],
                  ),
                ),
                SizedBox(height: 20),
                Text(_searchQuery.isEmpty ? "Popular Services Near You" : "Search Results", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
              ],
            ),
          ),
        ),
        StreamBuilder<List<GigModel>>(
          stream: _firebaseService.getAllGigs(),
          builder: (context, snapshot) {
            final String currentLoc = (context.findAncestorStateOfType<_MainNavigationState>())?._currentLocation ?? "";
            List<Map<String, dynamic>> allProviders = [];
            
            if (snapshot.hasData && snapshot.data!.isNotEmpty) {
              allProviders = snapshot.data!.map((gig) => gigToProviderMap(gig)).toList();
            } else {
              allProviders = [...staticProviders];
            }

            // FILTERING LOGIC
            List<Map<String, dynamic>> filteredProviders = allProviders;

            // DEDUPLICATION LOGIC - Ensure unique gigs by title and provider
            final Set<String> seenGigs = {};
            filteredProviders = filteredProviders.where((p) {
              final String gigKey = "${p['name']}_${p['title']}_${p['service']}".toLowerCase();
              if (seenGigs.contains(gigKey)) return false;
              seenGigs.add(gigKey);
              return true;
            }).toList();

            // Filter by search query
            if (_searchQuery.isNotEmpty) {
              filteredProviders = filteredProviders.where((p) {
                final name = p['name'].toString().toLowerCase();
                final service = p['service'].toString().toLowerCase();
                final desc = p['description'].toString().toLowerCase();
                return name.contains(_searchQuery) || service.contains(_searchQuery) || desc.contains(_searchQuery);
              }).toList();
            }

            // Filter by location if selected
            if (currentLoc.isNotEmpty && currentLoc != "Select Location" && _searchQuery.isEmpty) {
              final cityParts = currentLoc.split(',');
              final city = cityParts.length > 1 ? cityParts[cityParts.length - 2].trim().toLowerCase() : cityParts.last.trim().toLowerCase();
              
              final nearby = filteredProviders.where((g) {
                final desc = g['description']?.toString().toLowerCase() ?? "";
                return desc.contains(city);
              }).toList();
              
              if (nearby.isNotEmpty) filteredProviders = nearby;
            }
            
            if (filteredProviders.isEmpty) {
              return SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.all(40),
                  child: Column(
                    children: [
                      Icon(Icons.search_off, size: 60, color: Colors.grey),
                      SizedBox(height: 16),
                      Text("No services found for \"$_searchQuery\"", style: TextStyle(color: Colors.grey, fontSize: 16)),
                    ],
                  ),
                ),
              );
            }

            return SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) => ProviderCard(data: filteredProviders[index]),
                  childCount: filteredProviders.length,
                ),
              ),
            );
          },
        ),
        SliverToBoxAdapter(child: SizedBox(height: 80)),
      ],
    );
  }
}

class ProviderCard extends StatefulWidget {
  final Map<String, dynamic> data;
  ProviderCard({required this.data});

  @override
  _ProviderCardState createState() => _ProviderCardState();
}

class _ProviderCardState extends State<ProviderCard> {
  final FirebaseService _firebaseService = FirebaseService();
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    _checkFavorite();
  }

  void _checkFavorite() {
    final userId = _firebaseService.activeUserId;
    final gigId = widget.data['id'];
    if (userId == null || gigId == null) return;
    _firebaseService.getUserFavorites(userId).listen((favs) {
      if (mounted) {
        setState(() => _isFavorite = favs.contains(gigId));
      }
    });
  }

  void _toggleFavorite() async {
    final userId = _firebaseService.activeUserId;
    final gigId = widget.data['id'];
    if (userId == null || gigId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Please login to add favorites"), backgroundColor: Colors.orange),
      );
      return;
    }
    await _firebaseService.toggleFavorite(userId, gigId);
    setState(() => _isFavorite = !_isFavorite);
  }

  void _openDetail() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => ProviderDetailPage(data: widget.data)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    return InkWell(
      onTap: _openDetail,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
                  child: Image.network(
                    data['image'], 
                    height: 150, 
                    width: double.infinity, 
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      height: 150,
                      color: Colors.grey[200],
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.image_not_supported, color: Colors.grey[400], size: 40),
                            SizedBox(height: 8),
                            Text("Image load failed", style: TextStyle(color: Colors.grey[500], fontSize: 12)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -20,
                  left: 12,
                  child: Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
                    ),
                    child: CircleAvatar(
                      radius: 20,
                      backgroundImage: NetworkImage(data['profileImage'] ?? "https://picsum.photos/200"),
                    ),
                  ),
                ),
                Positioned(
                  top: 10,
                  right: 10,
                  child: GestureDetector(
                    onTap: _toggleFavorite,
                    child: Container(
                      padding: EdgeInsets.all(6),
                      decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(
                        _isFavorite ? Icons.favorite : Icons.favorite_border,
                        size: 20,
                        color: _isFavorite ? Colors.red : Color(0xFF002F34),
                      ),
                    ),
                  ),
                ),
                if (data['verified'])
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(color: Colors.yellow[700], borderRadius: BorderRadius.circular(4)),
                      child: Row(
                        children: [
                          Icon(Icons.verified, size: 14, color: Colors.white),
                          SizedBox(width: 4),
                          Text("VERIFIED", style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(12, 25, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text("Rs ${data['price']}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                      Row(
                        children: [
                          Icon(Icons.star, color: Colors.amber, size: 18),
                          Text(data['rating'], style: TextStyle(fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ],
                  ),
                  Text(data['title'] ?? data['name'], style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF002F34)), maxLines: 1, overflow: TextOverflow.ellipsis),
                  SizedBox(height: 2),
                  Text(data['name'], style: TextStyle(fontSize: 13, color: Colors.grey[600])),
                  SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(Icons.work_outline, size: 14, color: Colors.grey),
                      SizedBox(width: 4),
                      Text(data['service'], style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                    ],
                  ),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final currentUserId = FirebaseService().activeUserId;
                            if (currentUserId == null) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Please login to chat.")));
                              return;
                            }
                            
                            showDialog(context: context, barrierDismissible: false, builder: (_) => Center(child: CircularProgressIndicator()));
                            try {
                              String chatId = await FirebaseService().getOrCreateChat(
                                currentUserId, 
                                data['id'] ?? 'unknown_provider_id',
                                "Current User", 
                                data['name'] ?? 'Provider',
                                "https://picsum.photos/200", 
                                data['image'] ?? "https://picsum.photos/200"
                              );
                              Navigator.pop(context); // remove loading
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => IndividualChatPage(
                                    chatId: chatId,
                                    currentUserId: currentUserId,
                                    otherUserId: data['id'] ?? 'unknown_provider_id',
                                    otherUserName: data['name'] ?? 'Provider',
                                    otherUserImage: data['image'] ?? "https://picsum.photos/200",
                                    isOnline: data['verified'] ?? false,
                                    lastSeen: "Recently",
                                  ),
                                ),
                              );
                            } catch (e) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error opening chat")));
                            }
                          },
                          child: Text("Chat"),
                          style: OutlinedButton.styleFrom(foregroundColor: Color(0xFF002F34), side: BorderSide(color: Color(0xFF002F34))),
                        ),
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => ProviderDetailPage(data: data),
                              ),
                            );
                          },
                          icon: Icon(Icons.work_outline, size: 16),
                          label: Text("Hire"),
                          style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProviderDetailPage extends StatelessWidget {
  final Map<String, dynamic> data;
  ProviderDetailPage({required this.data});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF2F4F5),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 250,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    data['image'], 
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => Container(
                      color: Colors.grey[300],
                      child: Icon(Icons.image_not_supported, size: 50, color: Colors.grey),
                    ),
                  ),
                  Container(color: Colors.black.withOpacity(0.3)),
                ],
              ),
            ),
            leading: IconButton(
              icon: Container(
                padding: EdgeInsets.all(8),
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                child: Icon(Icons.arrow_back, color: Color(0xFF002F34)),
              ),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 30,
                        backgroundImage: NetworkImage(data['profileImage'] ?? "https://picsum.photos/200"),
                        backgroundColor: Colors.grey[200],
                      ),
                      SizedBox(width: 15),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(data['title'] ?? data['name'], style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                            SizedBox(height: 4),
                            Text("By ${data['name']} • ${data['service']}", style: TextStyle(fontSize: 14, color: Colors.grey[600])),
                          ],
                        ),
                      ),
                      if (data['verified'])
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(color: Colors.yellow[700], borderRadius: BorderRadius.circular(6)),
                          child: Row(
                            children: [
                              Icon(Icons.verified, size: 14, color: Colors.white),
                              SizedBox(width: 4),
                              Text("VERIFIED", style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 16),
                  Row(
                    children: [
                      Icon(Icons.star, color: Colors.amber, size: 22),
                      SizedBox(width: 6),
                      Text(data['rating'].toString(), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      Text(" (${data['reviewCount'] ?? 0} reviews)", style: TextStyle(color: Colors.grey)),
                      SizedBox(width: 20),
                      Text("Rs ${data['price']}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                    ],
                  ),
                  SizedBox(height: 24),
                  _detailSection("About", data['description'] ?? "No description available."),
                  SizedBox(height: 20),
                  _detailSection("Contact", ""),
                  SizedBox(height: 8),
                  _contactRow(Icons.phone, "Phone", data['phone'] ?? "Not available"),
                  _contactRow(Icons.location_on, "Location", data['location'] ?? "Lahore, Pakistan"),
                  SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () async {
                            final currentUserId = FirebaseService().activeUserId;
                            if (currentUserId == null) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Please login to chat.")));
                              return;
                            }
                            
                            showDialog(context: context, barrierDismissible: false, builder: (_) => Center(child: CircularProgressIndicator()));
                            try {
                              String chatId = await FirebaseService().getOrCreateChat(
                                currentUserId, 
                                data['id'] ?? 'unknown_provider_id',
                                "Current User", 
                                data['name'] ?? 'Provider',
                                "https://picsum.photos/200", 
                                data['image'] ?? "https://picsum.photos/200"
                              );
                              Navigator.pop(context); // remove loading
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => IndividualChatPage(
                                    chatId: chatId,
                                    currentUserId: currentUserId,
                                    otherUserId: data['id'] ?? 'unknown_provider_id',
                                    otherUserName: data['name'] ?? 'Provider',
                                    otherUserImage: data['image'] ?? "https://picsum.photos/200",
                                    isOnline: data['verified'] ?? false,
                                    lastSeen: "Recently",
                                  ),
                                ),
                              );
                            } catch (e) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error opening chat")));
                            }
                          },
                          icon: Icon(Icons.chat_bubble_outline),
                          label: Text("Chat"),
                          style: OutlinedButton.styleFrom(foregroundColor: Color(0xFF002F34), side: BorderSide(color: Color(0xFF002F34)), padding: EdgeInsets.symmetric(vertical: 14)),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final userId = FirebaseService().activeUserId;
                            if (userId == null) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Please login to hire.")));
                              return;
                            }
                            
                            showDialog(context: context, barrierDismissible: false, builder: (_) => Center(child: CircularProgressIndicator()));
                            final user = await FirebaseService().getUserData(userId);
                            Navigator.pop(context); // remove loading
                            
                            if (user != null) {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => OrderSubmissionPage(
                                    gigData: data,
                                    currentUser: user,
                                  ),
                                ),
                              );
                            }
                          },
                          icon: Icon(Icons.work_outline),
                          label: Text("Hire"),
                          style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white, padding: EdgeInsets.symmetric(vertical: 14)),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 30),
                  Text("Reviews", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                  SizedBox(height: 16),
                  StreamBuilder<List<ReviewModel>>(
                    stream: FirebaseService().getGigReviews(data['id'] ?? ""),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData || snapshot.data!.isEmpty) {
                        return Text("No reviews yet. Be the first to hire!", style: TextStyle(color: Colors.grey));
                      }
                      final reviews = snapshot.data!;
                      return Column(
                        children: reviews.map((r) => _buildReviewTile(r)).toList(),
                      );
                    },
                  ),
                  SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewTile(ReviewModel review) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.all(12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(radius: 15, backgroundImage: NetworkImage(review.clientImage.isNotEmpty ? review.clientImage : "https://picsum.photos/200")),
              SizedBox(width: 10),
              Text(review.clientName, style: TextStyle(fontWeight: FontWeight.bold)),
              Spacer(),
              Row(children: List.generate(5, (i) => Icon(Icons.star, color: i < review.rating ? Colors.amber : Colors.grey[300], size: 14))),
            ],
          ),
          SizedBox(height: 8),
          Text(review.comment, style: TextStyle(color: Colors.grey[700], fontSize: 14)),
        ],
      ),
    );
  }

  Widget _detailSection(String title, String content) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
        SizedBox(height: 8),
        Text(content, style: TextStyle(fontSize: 15, color: Colors.grey[700], height: 1.5)),
      ],
    );
  }

  Widget _contactRow(IconData icon, String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(10),
            decoration: BoxDecoration(color: Colors.grey[200], borderRadius: BorderRadius.circular(10)),
            child: Icon(icon, color: Color(0xFF002F34), size: 20),
          ),
          SizedBox(width: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 12, color: Colors.grey)),
              Text(value, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
            ],
          ),
        ],
      ),
    );
  }
}

class CategoryItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final List<String> subCats;
  CategoryItem({required this.icon, required this.label, this.subCats = const []});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context, 
          MaterialPageRoute(builder: (context) => SubCategoryPage(parentCategory: label, subCategories: subCats))
        );
      },
      child: Container(
        width: 85,
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Icon(icon, color: Color(0xFF002F34), size: 28),
            ),
            SizedBox(height: 8),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500), textAlign: TextAlign.center, maxLines: 1),
          ],
        ),
      ),
    );
  }
}

class SubCategoryPage extends StatelessWidget {
  final String parentCategory;
  final List<String> subCategories;

  SubCategoryPage({required this.parentCategory, required this.subCategories});

  final List<Map<String, dynamic>> mockProviders = [
    {"id": "p10", "name": "Zubair AC Tech", "service": "AC Mechanic", "price": "1200", "rating": "4.8", "verified": true, "image": "https://picsum.photos/200?10", "phone": "03041234567", "description": "AC repair and installation expert. All brands supported."},
    {"id": "p11", "name": "Hamza Fixers", "service": "AC Mechanic", "price": "1000", "rating": "4.5", "verified": false, "image": "https://picsum.photos/200?11", "phone": "03051234567", "description": "Quick AC service and gas filling at your doorstep."},
    {"id": "p12", "name": "Expert Car Care", "service": "Car Mechanic", "price": "2500", "rating": "4.9", "verified": true, "image": "https://picsum.photos/200?12", "phone": "03061234567", "description": "Full car diagnostics, engine overhaul, and maintenance services."},
    {"id": "p13", "name": "Bashir Motors", "service": "Car Mechanic", "price": "1500", "rating": "4.2", "verified": true, "image": "https://picsum.photos/200?13", "phone": "03071234567", "description": "Car repair and maintenance services."},
    {"id": "p14", "name": "Ali Electric", "service": "House Wiring", "price": "800", "rating": "4.6", "verified": false, "image": "https://picsum.photos/200?14", "phone": "03081234567", "description": "House wiring and electrical services."},
    // Labour (Mazdoor) Providers
    {"id": "p20", "name": "Ahmed Labour Group", "service": "General Construction Labour", "price": "1500", "rating": "4.5", "verified": true, "image": "https://picsum.photos/200?20", "phone": "03091234567", "description": "Professional construction labour team with 10+ years experience."},
    {"id": "p21", "name": "Raza Workers", "service": "Shuttering Labour", "price": "1800", "rating": "4.7", "verified": true, "image": "https://picsum.photos/200?21", "phone": "03101234567", "description": "Expert in concrete shuttering and framework setup."},
    {"id": "p22", "name": "Khalid Demolition", "service": "Demolition Worker", "price": "2000", "rating": "4.3", "verified": false, "image": "https://picsum.photos/200?22", "phone": "03111234567", "description": "Safe and efficient demolition services for buildings."},
    {"id": "p23", "name": "Yusuf Khudayi", "service": "Excavation Worker (Khudayi)", "price": "2500", "rating": "4.6", "verified": true, "image": "https://picsum.photos/200?23", "phone": "03121234567", "description": "Professional excavation and land digging services."},
    {"id": "p24", "name": "Tariq Malba", "service": "Debris Cleaning (Malba Safai)", "price": "1200", "rating": "4.4", "verified": true, "image": "https://picsum.photos/200?24", "phone": "03131234567", "description": "Quick debris cleaning and waste removal services."},
    // Mason (Mistry) Providers
    {"id": "p30", "name": "Iqbal Mason", "service": "Brick Mason", "price": "1600", "rating": "4.8", "verified": true, "image": "https://picsum.photos/200?30", "phone": "03141234567", "description": "Expert brick mason with 15+ years of experience."},
    {"id": "p31", "name": "Akbar Plaster", "service": "Plaster Specialist", "price": "1400", "rating": "4.6", "verified": true, "image": "https://picsum.photos/200?31", "phone": "03151234567", "description": "Professional plaster and wall finishing specialist."},
    {"id": "p32", "name": "Jamil Tiles", "service": "Floor Tile Fixer", "price": "1800", "rating": "4.7", "verified": false, "image": "https://picsum.photos/200?32", "phone": "03161234567", "description": "Expert floor tile installation and repair services."},
    {"id": "p33", "name": "Gulzar Marble", "service": "Marble & Granite Polisher", "price": "2200", "rating": "4.9", "verified": true, "image": "https://picsum.photos/200?33", "phone": "03171234567", "description": "Professional marble polishing and granite installation."},
    {"id": "p34", "name": "Nawab Lanter", "service": "Roof Concrete Pouring (Lanter Specialist)", "price": "3000", "rating": "4.5", "verified": true, "image": "https://picsum.photos/200?34", "phone": "03181234567", "description": "Specialist in roof concrete and lanter work."},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF2F4F5),
      appBar: AppBar(
        title: Text(parentCategory, style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: IconThemeData(color: Color(0xFF002F34)),
      ),
      body: StreamBuilder<List<GigModel>>(
        stream: FirebaseService().getGigsByCategory(parentCategory),
        builder: (context, snapshot) {
          List<Map<String, dynamic>> allRealProviders = [];
          if (snapshot.hasData) {
            allRealProviders = snapshot.data!.map((gig) => gigToProviderMap(gig)).toList();
          }

          return ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text("Select Specific Service", style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey[700])),
              ),
              Container(
                height: 50,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  itemCount: subCategories.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(subCategories[index]),
                      selected: false,
                      onSelected: (val) {
                        Navigator.push(context, MaterialPageRoute(builder: (context) => ProvidersListPage(serviceName: subCategories[index])));
                      },
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16.0),
                child: Text("All Providers in $parentCategory", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
              ),
              if (allRealProviders.isEmpty && !snapshot.hasData)
                Center(child: CircularProgressIndicator())
              else if (allRealProviders.isEmpty) ...[
                // Filter mocks to match the category loosely
                if (mockProviders.any((p) => p['service'].toString().toLowerCase().contains(parentCategory.toLowerCase().split(' ')[0])))
                  ...mockProviders.where((p) => p['service'].toString().toLowerCase().contains(parentCategory.toLowerCase().split(' ')[0])).map((data) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ProviderCard(data: data),
                  )).toList()
                else
                  Center(child: Padding(
                    padding: const EdgeInsets.all(32.0),
                    child: Text("No providers found in $parentCategory yet."),
                  ))
              ] else
                ...allRealProviders.map((data) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: ProviderCard(data: data),
                )).toList(),
            ],
          );
        }
      ),
    );
  }
}

class ProvidersListPage extends StatelessWidget {
  final String serviceName;
  ProvidersListPage({required this.serviceName});

  final List<Map<String, dynamic>> allProviders = [
    {"id": "p10", "name": "Zubair AC Tech", "service": "AC Mechanic", "price": "1200", "rating": "4.8", "verified": true, "image": "https://picsum.photos/200?10", "phone": "03041234567", "description": "AC repair and installation expert. All brands supported."},
    {"id": "p11", "name": "Hamza Fixers", "service": "AC Mechanic", "price": "1000", "rating": "4.5", "verified": false, "image": "https://picsum.photos/200?11", "phone": "03051234567", "description": "Quick AC service and gas filling at your doorstep."},
    {"id": "p12", "name": "Expert Car Care", "service": "Car Mechanic", "price": "2500", "rating": "4.9", "verified": true, "image": "https://picsum.photos/200?12", "phone": "03061234567", "description": "Full car diagnostics, engine overhaul, and maintenance services."},
    {"id": "p13", "name": "Bashir Motors", "service": "Car Mechanic", "price": "1500", "rating": "4.2", "verified": true, "image": "https://picsum.photos/200?13", "phone": "03071234567", "description": "Car repair and maintenance services."},
    {"id": "p15", "name": "Power House", "service": "House Wiring", "price": "2000", "rating": "4.7", "verified": true, "image": "https://picsum.photos/200?15", "phone": "03091234567", "description": "House wiring and electrical panel installation."},
    // Labour (Mazdoor) Providers
    {"id": "p20", "name": "Ahmed Labour Group", "service": "General Construction Labour", "price": "1500", "rating": "4.5", "verified": true, "image": "https://picsum.photos/200?20", "phone": "03091234567", "description": "Professional construction labour team with 10+ years experience."},
    {"id": "p21", "name": "Raza Workers", "service": "Shuttering Labour", "price": "1800", "rating": "4.7", "verified": true, "image": "https://picsum.photos/200?21", "phone": "03101234567", "description": "Expert in concrete shuttering and framework setup."},
    {"id": "p22", "name": "Khalid Demolition", "service": "Demolition Worker", "price": "2000", "rating": "4.3", "verified": false, "image": "https://picsum.photos/200?22", "phone": "03111234567", "description": "Safe and efficient demolition services for buildings."},
    {"id": "p23", "name": "Yusuf Khudayi", "service": "Excavation Worker (Khudayi)", "price": "2500", "rating": "4.6", "verified": true, "image": "https://picsum.photos/200?23", "phone": "03121234567", "description": "Professional excavation and land digging services."},
    {"id": "p24", "name": "Tariq Malba", "service": "Debris Cleaning (Malba Safai)", "price": "1200", "rating": "4.4", "verified": true, "image": "https://picsum.photos/200?24", "phone": "03131234567", "description": "Quick debris cleaning and waste removal services."},
    // Mason (Mistry) Providers
    {"id": "p30", "name": "Iqbal Mason", "service": "Brick Mason", "price": "1600", "rating": "4.8", "verified": true, "image": "https://picsum.photos/200?30", "phone": "03141234567", "description": "Expert brick mason with 15+ years of experience."},
    {"id": "p31", "name": "Akbar Plaster", "service": "Plaster Specialist", "price": "1400", "rating": "4.6", "verified": true, "image": "https://picsum.photos/200?31", "phone": "03151234567", "description": "Professional plaster and wall finishing specialist."},
    {"id": "p32", "name": "Jamil Tiles", "service": "Floor Tile Fixer", "price": "1800", "rating": "4.7", "verified": false, "image": "https://picsum.photos/200?32", "phone": "03161234567", "description": "Expert floor tile installation and repair services."},
    {"id": "p33", "name": "Gulzar Marble", "service": "Marble & Granite Polisher", "price": "2200", "rating": "4.9", "verified": true, "image": "https://picsum.photos/200?33", "phone": "03171234567", "description": "Professional marble polishing and granite installation."},
    {"id": "p34", "name": "Nawab Lanter", "service": "Roof Concrete Pouring (Lanter Specialist)", "price": "3000", "rating": "4.5", "verified": true, "image": "https://picsum.photos/200?34", "phone": "03181234567", "description": "Specialist in roof concrete and lanter work."},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF2F4F5),
      appBar: AppBar(
        title: Text(serviceName, style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: IconThemeData(color: Color(0xFF002F34)),
      ),
      body: StreamBuilder<List<GigModel>>(
        stream: FirebaseService().getGigsBySubcategory(serviceName),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return Center(child: CircularProgressIndicator());
          
          List<Map<String, dynamic>> combinedProviders = [];
          if (snapshot.hasData) {
            combinedProviders = snapshot.data!.map((gig) => gigToProviderMap(gig)).toList();
          }

          // Add mock providers if they match the subcategory and we don't have enough real ones
          final filteredMocks = allProviders.where((p) => p['service'] == serviceName).toList();
          if (combinedProviders.isEmpty) combinedProviders.addAll(filteredMocks);

          if (combinedProviders.isEmpty) {
            return Center(child: Text("No providers found for $serviceName"));
          }

          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: combinedProviders.length,
            itemBuilder: (context, index) => ProviderCard(data: combinedProviders[index]),
          );
        }
      ),
    );
  }
}

class AllCategoriesPage extends StatelessWidget {
  final Map<String, List<String>> allData = {
    // 1. Home & Maintenance Services (Ghareloo Khidmaat)
    "Plumber": ["Pipe Leakages", "Tap Repair", "Washroom Fitting", "Water Tank", "Geyser Repair", "Kitchen Fitting"],
    "Electrician": ["House Wiring", "Switchboards", "Fan Repair", "AC Electrician", "Generator Tech", "Solar Panels", "Appliance Repair"],
    "Carpenter": ["Furniture Repair", "Door Fixing", "New Furniture Design", "Wood Polishing", "Cabinet Making"],
    "Painter": ["Wall Paint", "Furniture Polish", "Exterior Paint", "Texture", "Wallpaper", "Wood Coating"],
    "AC & Appliances": ["AC Service", "AC Installation", "Fridge Repair", "Washing Machine Repair", "Microwave Repair"],
    "Cleaning & Pest Control": ["Home Deep Cleaning", "Carpet Wash", "Sofa Cleaning", "Kitchen Cleaning", "Pest Control", "Termite Treatment"],
    
    // 2. IT, Software, & Digital Marketing (Freelancing)
    "Website & App Dev": ["WordPress Website", "Custom Software", "Flutter Mobile Apps", "Web Development", "E-commerce Store"],
    "Graphics Design": ["YouTube Thumbnails", "Social Media Posts", "Logo Design", "Canva Design", "PicsArt Work", "Banner Design"],
    "Digital Marketing": ["SEO Services", "Social Media Management", "Online Campaigns", "Facebook Ads", "Google Ads"],
    "Video & Content": ["Video Editing", "CapCut Templates", "Reels Editing", "Voice Over", "Script Writing"],
    
    // 3. Personal & Professional Services
    "Tutoring & Tutors": ["Quran Tutor", "Home Tutor", "English Learning", "Math Tutoring", "Statistics Help", "IELTS/PTE Preparation"],
    "Beautician & Parlour": ["Bridal Makeup", "Party Makeup", "Facial & Skin Care", "Hair Styling", "Nail Art", "Mehndi Design"],
    "Photography": ["Event Photography", "Wedding Vlogs", "Birthday Shoot", "Portrait Photos", "Video Coverage"],
    "Tailoring & Boutique": ["Custom Stitching", "Alteration", "Designer Dresses", "Suit Tailoring", "Embroidery"],
    
    // 4. Local Logistics & Miscellaneous
    "Mechanics & Repair": ["Car Mechanic", "Bike Mechanic", "Water Motor Mechanic", "Electric Motor", "Generator Mechanic", "Engine Expert", "Oil Change"],
    "Delivery & Courier": ["Parcel Delivery", "Document Courier", "Heavy Items Transport", "Same Day Delivery", "Intercity Transport"],
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("All Categories", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        iconTheme: IconThemeData(color: Color(0xFF002F34)),
      ),
      body: ListView(
        children: allData.keys.map((cat) => ExpansionTile(
          title: Text(cat, style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
          children: allData[cat]!.map((sub) => ListTile(
            title: Text(sub),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (context) => SubCategoryPage(parentCategory: cat, subCategories: allData[cat]!)));
            },
          )).toList(),
        )).toList(),
      ),
    );
  }
}

class AccountPage extends StatelessWidget {
  final UserModel? profile;
  final VoidCallback onVerifyRequested;
  final bool isProviderMode;
  final Function(bool) onToggleMode;
  final VoidCallback onLogout;

  AccountPage({
    this.profile,
    required this.onVerifyRequested,
    required this.isProviderMode,
    required this.onToggleMode,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    if (profile == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.account_circle, size: 100, color: Colors.grey),
            SizedBox(height: 20),
            Text("No Profile Found", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            SizedBox(height: 10),
            Text("Please create a profile using the + button", style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    bool isFreelancer = profile!.isFreelancer;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("My Account", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        actions: [
          IconButton(
            icon: Icon(Icons.edit_outlined, color: Color(0xFF002F34)),
            onPressed: () => Navigator.push(
              context, 
              MaterialPageRoute(builder: (context) => EditProfilePage(user: profile!))
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(24),
              color: Colors.grey[50],
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 40, 
                    backgroundColor: Colors.grey[200], 
                    backgroundImage: profile!.profileImage != null ? NetworkImage(profile!.profileImage!) : null,
                    child: profile!.profileImage == null ? Icon(Icons.person, size: 40, color: Colors.grey) : null,
                  ),
                  SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(profile!.fullName, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                            if (profile!.isVerified) ...[
                              SizedBox(width: 8),
                              Icon(Icons.verified, color: Colors.yellow[700], size: 20),
                            ],
                          ],
                        ),
                        Text(isProviderMode ? "FREELANCER" : "CLIENT", style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                        if (!profile!.isVerified)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: ElevatedButton.icon(
                              onPressed: onVerifyRequested,
                              icon: Icon(Icons.verified_user, size: 16),
                              label: Text("Get Verified"),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Color(0xFF002F34),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(horizontal: 12, vertical: 0),
                                textStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailSection(isProviderMode ? "Business Details" : "Personal Details", [
                    if (isProviderMode && profile!.service != null) _buildDetailRow(Icons.work, "Speciality", profile!.service!),
                    if (isProviderMode && profile!.hourlyRate != null) _buildDetailRow(Icons.payments, "Hourly Rate", "RS ${profile!.hourlyRate}"),
                    if (isProviderMode && profile!.qualifications != null) _buildDetailRow(Icons.school, "Qualifications", profile!.qualifications!),
                    _buildDetailRow(Icons.phone, "Phone", profile!.phone),
                    _buildDetailRow(Icons.location_on, "Location", profile!.location),
                  ], onEdit: () => _showBusinessDetailsDialog(context)),
                  if (isProviderMode) ...[
                    if (profile!.skills != null && profile!.skills!.isNotEmpty) ...[
                      SizedBox(height: 30),
                      _buildDetailSection("Skills & Expertise", [
                        Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: profile!.skills!.map((skill) => Container(
                              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: Color(0xFF002F34).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(color: Color(0xFF002F34).withOpacity(0.3)),
                              ),
                              child: Text(skill, style: TextStyle(color: Color(0xFF002F34), fontSize: 12, fontWeight: FontWeight.w500)),
                            )).toList(),
                          ),
                        ),
                      ], onEdit: () => _showEditSkillsDialog(context, profile!.skills ?? [])),
                    ],
                    SizedBox(height: 30),
                    _buildDetailSection("Professional Description", [
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(profile!.description ?? 'No description provided.', style: TextStyle(color: Colors.grey[700], height: 1.5)),
                      ),
                    ], onEdit: () => _showEditDialog(context, "description", "Professional Description", profile!.description ?? "")),
                  ],
                  SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => onToggleMode(!isProviderMode),
                      icon: Icon(isProviderMode ? Icons.person : Icons.work),
                      label: Text(isProviderMode ? "Switch to Client Mode" : "Switch to Freelancer Mode"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isProviderMode ? Colors.orange : Color(0xFF002F34),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.all(12),
                      ),
                    ),
                  ),
                  SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onLogout,
                      icon: Icon(Icons.logout),
                      label: Text("Logout"),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.red,
                        side: BorderSide(color: Colors.red),
                        padding: EdgeInsets.all(12),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailSection(String title, List<Widget> children, {VoidCallback? onEdit}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
            if (onEdit != null)
              IconButton(
                icon: Icon(Icons.edit, size: 18, color: Color(0xFF002F34)),
                onPressed: onEdit,
                constraints: BoxConstraints(),
                padding: EdgeInsets.zero,
              ),
          ],
        ),
        Divider(),
        ...children,
      ],
    );
  }

  void _showEditDialog(BuildContext context, String field, String title, String initialValue) {
    final controller = TextEditingController(text: initialValue);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Edit $title"),
        content: TextField(
          controller: controller,
          maxLines: field == "description" ? 5 : 1,
          decoration: InputDecoration(border: OutlineInputBorder(), hintText: "Enter $title"),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              await FirebaseService().updateProfile(profile!.uid, {field: controller.text.trim()});
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("$title updated!")));
            },
            child: Text("Save"),
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showEditSkillsDialog(BuildContext context, List<String> currentSkills) {
    final controller = TextEditingController(text: currentSkills.join(", "));
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Edit Skills"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: controller,
              decoration: InputDecoration(border: OutlineInputBorder(), hintText: "Enter skills separated by commas", helperText: "e.g. Wiring, Repair, Plumbing"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              final skills = controller.text.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
              await FirebaseService().updateProfile(profile!.uid, {'skills': skills});
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Skills updated!")));
            },
            child: Text("Save"),
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  void _showBusinessDetailsDialog(BuildContext context) {
    final phoneController = TextEditingController(text: profile!.phone);
    final locController = TextEditingController(text: profile!.location);
    final rateController = TextEditingController(text: profile!.hourlyRate?.toString() ?? "");
    final qualController = TextEditingController(text: profile!.qualifications ?? "");
    final specController = TextEditingController(text: profile!.service ?? "");

    final List<String> allSpecialities = [
      "Plumber", "Electrician", "Carpenter", "Painter", "Beautician", "Tutors", "Mechanics", "AC & Appliances", 
      "Cleaning & Pest Control", "Website & App Dev", "Graphics Design", "Digital Marketing", "Video & Content",
      "Photography", "Tailoring & Boutique", "Auto Repair", "Delivery & Courier",
      "Pipe Leakages", "Tap Repair", "Washroom Fitting", "Kitchen Fitting", "Tank Cleaning", "Drainage Repair",
      "House Wiring", "Switchboards", "Fan Repair", "Appliance Repair", "UPS/Solar Setup", "Safety Check",
      "Furniture Repair", "Door Fixing", "New Furniture", "Wood Polishing", "Cabinet Making", "Lock Fixing",
      "Wall Paint", "Exterior Paint", "Texture", "Bridal Makeup", "Party Makeup", "Facial", "Hair Styling", "Mehndi",
      "Quran Tutor", "Home Tutor", "English Speaking", "Math & Physics", "Car Mechanic", "Bike Mechanic",
      "AC Service", "Fridge Repair", "Washing Machine", "Microwave", "Home Deep Cleaning", "Pest Control",
      "WordPress", "Flutter Apps", "Web Development", "UI/UX Design", "Logo Design", "SEO", "Video Editing"
    ];

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Edit Business Details"),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isProviderMode) ...[
                Autocomplete<String>(
                  initialValue: TextEditingValue(text: profile!.service ?? ""),
                  optionsBuilder: (TextEditingValue textEditingValue) {
                    if (textEditingValue.text == '') return const Iterable<String>.empty();
                    return allSpecialities.where((String option) {
                      return option.toLowerCase().contains(textEditingValue.text.toLowerCase());
                    });
                  },
                  onSelected: (String selection) {
                    specController.text = selection;
                  },
                  fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                    // Sync our controller with the autocomplete controller
                    if (specController.text.isNotEmpty && controller.text.isEmpty) {
                      controller.text = specController.text;
                    }
                    controller.addListener(() => specController.text = controller.text);
                    return TextField(
                      controller: controller,
                      focusNode: focusNode,
                      decoration: InputDecoration(labelText: "Speciality (Searchable)", hintText: "e.g. Plumber, AC Repair"),
                    );
                  },
                ),
                SizedBox(height: 10),
              ],
              TextField(controller: phoneController, decoration: InputDecoration(labelText: "Phone")),
              TextField(controller: locController, decoration: InputDecoration(labelText: "Location")),
              if (isProviderMode) ...[
                TextField(controller: rateController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: "Hourly Rate (RS)")),
                TextField(controller: qualController, decoration: InputDecoration(labelText: "Qualifications")),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              await FirebaseService().updateProfile(profile!.uid, {
                'phone': phoneController.text.trim(),
                'location': locController.text.trim(),
                'hourlyRate': double.tryParse(rateController.text.trim()),
                'qualifications': qualController.text.trim(),
                'service': specController.text.trim(),
              });
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Business details updated!")));
            },
            child: Text("Save"),
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Color(0xFF002F34)),
          SizedBox(width: 12),
          Text("$label: ", style: TextStyle(fontWeight: FontWeight.w500, color: Colors.grey[600])),
          Expanded(child: Text(value, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.black87))),
        ],
      ),
    );
  }
}

class OrdersPage extends StatelessWidget {
  final String userId;
  final bool isFreelancer;

  OrdersPage({required this.userId, required this.isFreelancer});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF2F4F5),
      appBar: AppBar(
        title: Text(isFreelancer ? "Freelancer Orders" : "My Orders", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: StreamBuilder<List<OrderModel>>(
        stream: FirebaseService().getUserOrders(userId, isFreelancer),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return Center(child: CircularProgressIndicator());
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.assignment_late_outlined, size: 80, color: Colors.grey),
                  SizedBox(height: 16),
                  Text("No orders yet", style: TextStyle(fontSize: 18, color: Colors.grey[700])),
                ],
              ),
            );
          }

          final orders = snapshot.data!;
          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: orders.length,
            itemBuilder: (context, index) {
              final order = orders[index];
              return _buildOrderCard(context, order);
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, OrderModel order) {
    return Container(
      margin: EdgeInsets.only(bottom: 16),
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(order.id, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey[600], fontSize: 12)),
              _buildStatusBadge(order.status),
            ],
          ),
          Divider(height: 24),
          Text(order.gigTitle ?? "Professional Service", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
          SizedBox(height: 12),
          _orderRow(Icons.person_outline, isFreelancer ? "Client" : "Freelancer", isFreelancer ? order.clientName : order.freelancerName),
          _orderRow(Icons.calendar_today_outlined, "Due Date", order.deliveryDate.toString().split(' ')[0]),
          _orderRow(Icons.payments_outlined, "Amount", "RS ${order.price}"),
          if (order.status == 'disputed')
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text("Issue: ${order.disputeReason}", style: TextStyle(color: Colors.red, fontSize: 12, fontWeight: FontWeight.bold)),
            ),
          SizedBox(height: 16),
          _buildActionButtons(context, order),
        ],
      ),
    );
  }

  Widget _buildStatusBadge(String status) {
    Color color = Colors.grey;
    if (status == 'pending') color = Colors.orange;
    if (status == 'delivered') color = Colors.blue;
    if (status == 'completed') color = Colors.green;
    if (status == 'paid') color = Colors.teal;
    if (status == 'disputed') color = Colors.red;

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
      child: Text(status.toUpperCase(), style: TextStyle(color: color, fontSize: 10, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildActionButtons(BuildContext context, OrderModel order) {
    if (isFreelancer) {
      if (order.status == 'pending') {
        return Row(
          children: [
            Expanded(
              child: ElevatedButton(
                onPressed: () => FirebaseService().updateOrderStatus(order.id, 'delivered'),
                child: Text("Mark as Complete"),
                style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
              ),
            ),
          ],
        );
      }
    } else {
      // Client Actions
      if (order.status == 'delivered') {
        return Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () => _showReportIssueDialog(context, order.id),
                child: Text("Report Issue"),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: BorderSide(color: Colors.red)),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                onPressed: () {
                  FirebaseService().updateOrderStatus(order.id, 'completed');
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Order confirmed! Please proceed to payment."), backgroundColor: Colors.green));
                },
                child: Text("Confirm"),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
              ),
            ),
          ],
        );
      }
      if (order.status == 'completed') {
        return SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              Navigator.push(context, MaterialPageRoute(builder: (context) => PaymentScreen(order: order)));
            },
            child: Text("Proceed to Payment"),
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
          ),
        );
      }
      if (order.status == 'paid' && !order.hasReview) {
         return SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => _showReviewDialog(context, order),
            child: Text("Give Review"),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.amber[700], foregroundColor: Colors.white),
          ),
        );
      }
    }
    return SizedBox.shrink();
  }

  void _showReportIssueDialog(BuildContext context, String orderId) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Report Issue"),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(hintText: "What is the issue?"),
          maxLines: 3,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          ElevatedButton(
            onPressed: () {
              if (controller.text.isNotEmpty) {
                FirebaseService().updateOrderStatus(orderId, 'disputed', disputeReason: controller.text);
                Navigator.pop(context);
              }
            },
            child: Text("Submit"),
          ),
        ],
      ),
    );
  }

  void _showReviewDialog(BuildContext context, OrderModel order) {
    double rating = 5.0;
    final commentController = TextEditingController();

    bool isSubmitting = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text("Rate the Freelancer"),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(5, (index) => IconButton(
                  icon: Icon(index < rating ? Icons.star : Icons.star_border, color: Colors.amber, size: 30),
                  onPressed: isSubmitting ? null : () => setState(() => rating = index + 1.0),
                )),
              ),
              SizedBox(height: 16),
              TextField(
                controller: commentController,
                enabled: !isSubmitting,
                decoration: InputDecoration(hintText: "Write your review here...", border: OutlineInputBorder()),
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(context), 
              child: Text("Skip")
            ),
            ElevatedButton(
              onPressed: isSubmitting ? null : () async {
                setState(() => isSubmitting = true);
                try {
                  final review = ReviewModel(
                    id: "", // Auto-generated
                    gigId: order.gigId,
                    orderId: order.id,
                    clientId: order.clientId,
                    clientName: order.clientName,
                    clientImage: order.clientImage,
                    freelancerId: order.freelancerId,
                    rating: rating,
                    comment: commentController.text,
                    createdAt: DateTime.now(),
                  );
                  await FirebaseService().submitReview(review);
                  if (context.mounted) Navigator.pop(context);
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Review submitted! Thank you."), backgroundColor: Colors.green));
                } catch (e) {
                  if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
                } finally {
                  if (context.mounted) setState(() => isSubmitting = false);
                }
              },
              child: isSubmitting 
                ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) 
                : Text("Submit"),
              style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
            ),
          ],
        ),
      ),
    );
  }

  Widget _orderRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 16, color: Colors.grey),
          SizedBox(width: 8),
          Text("$label: ", style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          Text(value, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
        ],
      ),
    );
  }
}

class VerificationPaymentDialog extends StatefulWidget {
  final VoidCallback onSuccess;
  VerificationPaymentDialog({required this.onSuccess});

  @override
  _VerificationPaymentDialogState createState() => _VerificationPaymentDialogState();
}

class _VerificationPaymentDialogState extends State<VerificationPaymentDialog> {
  String? _selectedMethod;
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  bool _isProcessing = false;
  bool _otpSent = false;
  String? _errorText;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        child: Container(
          padding: EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.verified_user, size: 60, color: Color(0xFF002F34)),
              SizedBox(height: 16),
              Text("Get Verified Account", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text("Verify your identity and build trust", style: TextStyle(color: Colors.grey, fontSize: 14)),
              SizedBox(height: 20),
              Container(
                padding: EdgeInsets.all(16),
                decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Verification Fee:", style: TextStyle(fontWeight: FontWeight.bold)),
                    Text("RS 1000", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green)),
                  ],
                ),
              ),
              if (!_otpSent) ...[
                SizedBox(height: 20),
                Align(alignment: Alignment.centerLeft, child: Text("Select Payment Method", style: TextStyle(fontWeight: FontWeight.bold))),
                SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _methodTile("EasyPaisa", "assets/easypaisa.png")),
                    SizedBox(width: 10),
                    Expanded(child: _methodTile("JazzCash", "assets/jazzcash.png")),
                  ],
                ),
                if (_selectedMethod != null) ...[
                  SizedBox(height: 20),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      hintText: "Enter $_selectedMethod Number",
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                      errorText: _errorText,
                    ),
                  ),
                ],
              ] else ...[
                SizedBox(height: 30),
                Text("Enter OTP Sent to ${_phoneController.text}", style: TextStyle(fontWeight: FontWeight.bold)),
                SizedBox(height: 10),
                TextField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  maxLength: 4,
                  style: TextStyle(fontSize: 24, letterSpacing: 10, fontWeight: FontWeight.bold),
                  decoration: InputDecoration(
                    hintText: "0000",
                    filled: true,
                    fillColor: Colors.grey[100],
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                    errorText: _errorText,
                  ),
                ),
                Text("For demo use OTP: 1234", style: TextStyle(color: Colors.grey, fontSize: 12)),
              ],
              SizedBox(height: 30),
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isProcessing ? null : () async {
                    if (!_otpSent) {
                      if (_selectedMethod == null) {
                        setState(() => _errorText = "Select payment method");
                        return;
                      }
                      if (_phoneController.text.length < 10) {
                        setState(() => _errorText = "Enter valid phone number");
                        return;
                      }
                      setState(() {
                        _isProcessing = true;
                        _errorText = null;
                      });
                      
                      // Simulate account existence check
                      await Future.delayed(Duration(seconds: 2));
                      
                      // For demo: numbers starting with 03 and having 11 digits are considered valid accounts
                      bool accountExists = _phoneController.text.startsWith("03") && _phoneController.text.length == 11;
                      
                      if (!accountExists) {
                        setState(() {
                          _isProcessing = false;
                          _errorText = "No $_selectedMethod account found on this number!";
                        });
                        return;
                      }

                      setState(() {
                        _isProcessing = false;
                        _otpSent = true;
                      });
                    } else {
                      if (_otpController.text != "1234") {
                        setState(() => _errorText = "Invalid OTP! Use 1234");
                        return;
                      }
                      setState(() {
                        _isProcessing = true;
                        _errorText = null;
                      });
                      await Future.delayed(Duration(seconds: 2));
                      widget.onSuccess();
                      Navigator.pop(context);
                    }
                  },
                  child: _isProcessing 
                    ? CircularProgressIndicator(color: Colors.white, strokeWidth: 2) 
                    : Text(_otpSent ? "Verify & Pay" : "Send OTP", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF002F34),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              if (_otpSent) 
                TextButton(
                  onPressed: () => setState(() => _otpSent = false),
                  child: Text("Change Number", style: TextStyle(color: Color(0xFF002F34))),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _methodTile(String name, String image) {
    bool isSelected = _selectedMethod == name;
    return InkWell(
      onTap: () => setState(() => _selectedMethod = name),
      child: Container(
        padding: EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: isSelected ? Color(0xFF002F34) : Colors.grey[300]!, width: 2),
          borderRadius: BorderRadius.circular(8),
          color: isSelected ? Color(0xFF002F34).withOpacity(0.05) : Colors.transparent,
        ),
        child: Column(
          children: [
            Icon(Icons.payment, size: 24, color: isSelected ? Color(0xFF002F34) : Colors.grey),
            SizedBox(height: 4),
            Text(name, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
          ],
        ),
      ),
    );
  }
}

class ProviderDashboard extends StatelessWidget {
  final VoidCallback onCreateGig;

  ProviderDashboard({required this.onCreateGig});

  final List<Map<String, dynamic>> otherProviders = [
    {"id": "p1", "name": "Ahmed Ali", "service": "Electrician", "price": "500", "rating": "4.8", "verified": true, "image": "https://picsum.photos/200?1", "phone": "03001234567", "description": "Professional electrician with 10+ years experience. Expert in wiring, circuits, and electrical repairs."},
    {"id": "p2", "name": "Zubair Khan", "service": "Plumber", "price": "400", "rating": "4.5", "verified": false, "image": "https://picsum.photos/200?2", "phone": "03011234567", "description": "Experienced plumber specializing in pipe fitting, leak repairs, and bathroom installations."},
    {"id": "p3", "name": "Kamran Sheikh", "service": "Mechanic", "price": "800", "rating": "4.9", "verified": true, "image": "https://picsum.photos/200?3", "phone": "03021234567", "description": "Certified auto mechanic. Expert in engine repairs, diagnostics, and vehicle maintenance."},
    {"id": "p4", "name": "Asif Jan", "service": "Painter", "price": "600", "rating": "4.2", "verified": true, "image": "https://picsum.photos/200?4", "phone": "03031234567", "description": "Skilled painter for interior and exterior work. Quality finishes at affordable rates."},
    {"id": "p5", "name": "Nadeem AC Tech", "service": "AC Mechanic", "price": "1200", "rating": "4.7", "verified": true, "image": "https://picsum.photos/200?5", "phone": "03041234567", "description": "AC repair and gas filling expert. Fast and reliable service."},
    {"id": "p6", "name": "Rashid Electric", "service": "House Wiring", "price": "700", "rating": "4.6", "verified": false, "image": "https://picsum.photos/200?6", "phone": "03051234567", "description": "Complete house wiring and electrical safety solutions."},
  ];

  @override
  Widget build(BuildContext context) {
    final state = context.findAncestorStateOfType<_MainNavigationState>();
    final gigsStream = state?._gigsStream;
    
    return Scaffold(
      backgroundColor: Color(0xFFF2F4F5),
      appBar: AppBar(
        title: Text("Dashboard", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        actions: [
          TextButton.icon(
            onPressed: () {
              final userId = state?._currentUser?.uid ?? FirebaseService().activeUserId;
              Navigator.push(context, MaterialPageRoute(builder: (context) => MyGigsPage(userId: userId ?? '', onCreateGig: onCreateGig)));
            },
            icon: Icon(Icons.work, color: Color(0xFF002F34)),
            label: Text("My Gigs", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(110),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
            ),
            child: Column(
              children: [
                // Location Selector
                InkWell(
                  onTap: (context.findAncestorStateOfType<_MainNavigationState>())?._openLocationPicker,
                  child: Row(
                    children: [
                      Icon(Icons.location_on, color: Color(0xFF002F34), size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          (context.findAncestorStateOfType<_MainNavigationState>())?._currentLocation ?? "Select Location",
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF002F34)),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Icon(Icons.keyboard_arrow_down, color: Color(0xFF002F34)),
                    ],
                  ),
                ),
                SizedBox(height: 12),
                // Search Bar
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: "Find services, freelancers...",
                      prefixIcon: Icon(Icons.search, color: Colors.grey),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.all(16),
        children: [
          // Other Services Section
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Available Services", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
              TextButton(
                onPressed: () {},
                child: Text("See all", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          SizedBox(height: 12),
          ...otherProviders.map((data) => ProviderCard(data: data)),
          SizedBox(height: 80),
        ],
      ),
    );
  }
}

class MyGigsPage extends StatelessWidget {
  final String userId;
  final VoidCallback onCreateGig;

  MyGigsPage({required this.userId, required this.onCreateGig});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Color(0xFFF2F4F5),
      appBar: AppBar(
        title: Text("My Gigs", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Color(0xFF002F34)),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          TextButton.icon(
            onPressed: () {
              Navigator.pop(context); // Go back before opening create gig
              onCreateGig();
            },
            icon: Icon(Icons.add_circle_outline, color: Color(0xFF002F34)),
            label: Text("Create Gig", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: StreamBuilder<List<GigModel>>(
        stream: FirebaseService().getUserGigs(userId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text("Error loading gigs: ${snapshot.error}", style: TextStyle(color: Colors.red)));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }
          final gigs = snapshot.data ?? [];
          
          if (gigs.isEmpty) {
            return Center(
              child: Container(
                margin: EdgeInsets.all(24),
                padding: EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.work_outline, size: 60, color: Colors.grey[300]),
                    SizedBox(height: 16),
                    Text("No Gigs Yet", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                    SizedBox(height: 8),
                    Text("Create your first gig to start selling", style: TextStyle(color: Colors.grey)),
                    SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onCreateGig();
                      },
                      icon: Icon(Icons.add),
                      label: Text("Create New Gig"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF002F34),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }
          
          return ListView.builder(
            padding: EdgeInsets.all(16),
            itemCount: gigs.length,
            itemBuilder: (context, index) {
              final gig = gigs[index];
              return Card(
                margin: EdgeInsets.only(bottom: 16),
                elevation: 2,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (gig.images.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                        child: Image.network(
                          gig.images.first,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (c, e, s) => Container(
                            height: 150,
                            color: Colors.grey[300],
                            child: Icon(Icons.image, size: 50, color: Colors.grey),
                          ),
                        ),
                      ),
                    Padding(
                      padding: EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            gig.title,
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34)),
                          ),
                          SizedBox(height: 8),
                          Text(
                            gig.description,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                          SizedBox(height: 12),
                          Row(
                            children: [
                              Icon(Icons.work_outline, size: 16, color: Color(0xFF002F34)),
                              SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  gig.category,
                                  style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: gig.tags.map((kw) => Chip(
                              label: Text(kw, style: TextStyle(fontSize: 10)),
                              backgroundColor: Color(0xFF002F34).withOpacity(0.1),
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              padding: EdgeInsets.zero,
                            )).toList(),
                          ),
                          Divider(height: 24),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text("Starting at", style: TextStyle(fontSize: 12, color: Colors.grey)),
                                  Text("RS ${gig.startingPrice.toInt()}", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                                ],
                              ),
                              Row(
                                children: [
                                  IconButton(
                                    icon: Icon(Icons.edit_outlined, color: Colors.blue, size: 22),
                                    onPressed: () {
                                      Navigator.push(context, MaterialPageRoute(builder: (context) => CreateGigPage(
                                        existingGig: gig,
                                        onComplete: (data) async {
                                          await FirebaseService().updateGig(gig.id, data);
                                        },
                                      )));
                                    },
                                    tooltip: "Edit Gig",
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.delete_outline, color: Colors.red, size: 22),
                                    onPressed: () => _showDeleteGigDialog(context, gig.id),
                                    tooltip: "Delete Gig",
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }

  void _showDeleteGigDialog(BuildContext context, String gigId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Delete Gig"),
        content: Text("Are you sure you want to delete this gig? This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseService().deleteGig(gigId);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Gig deleted successfully")));
            },
            child: Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}

class ChatsPage extends StatelessWidget {
  String _formatLastMessage(String? msg) {
    if (msg == null || msg.isEmpty) return "Start a conversation";
    if (msg.startsWith("http") && msg.contains("firebasestorage")) {
      if (msg.contains("voice_notes") || msg.contains(".m4a") || msg.contains(".mp3")) return "🎤 Voice Note";
      if (msg.contains("videos") || msg.contains(".mp4")) return "🎥 Video";
      return "📷 Image";
    }
    return msg;
  }

  void _showDeleteChatDialog(BuildContext context, String chatId, String userName) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Delete Chat?"),
        content: Text("Are you sure you want to delete your conversation with $userName? This will delete all messages permanently."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await FirebaseService().deleteChat(chatId);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Chat deleted successfully")));
            },
            child: Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
  @override
  Widget build(BuildContext context) {
    final currentUserId = FirebaseService().activeUserId;
    
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("Chats", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 1,
      ),
      body: currentUserId == null 
        ? Center(child: Text("Please login to see your chats."))
        : StreamBuilder<List<ChatModel>>(
            stream: FirebaseService().getUserChats(currentUserId),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.chat_bubble_outline, size: 64, color: Colors.grey[300]),
                      SizedBox(height: 16),
                      Text("No chats yet.", style: TextStyle(color: Colors.grey[600], fontSize: 16)),
                    ],
                  ),
                );
              }

              final chats = snapshot.data!;
              
              return ListView.separated(
                itemCount: chats.length,
                separatorBuilder: (context, index) => Divider(height: 1, color: Colors.grey[200]),
                itemBuilder: (context, index) {
                  final chat = chats[index];
                  
                  // Determine the other participant
                  final isParticipant1 = chat.participant1Id == currentUserId;
                  final otherUserId = isParticipant1 ? chat.participant2Id : chat.participant1Id;
                  final otherUserName = isParticipant1 ? chat.participant2Name : chat.participant1Name;
                  final otherUserImage = isParticipant1 ? chat.participant2Image : chat.participant1Image;
                  
                  return ListTile(
                    onLongPress: () => _showDeleteChatDialog(context, chat.id, otherUserName),
                    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: CircleAvatar(
                      radius: 28,
                      backgroundImage: NetworkImage(otherUserImage.isNotEmpty ? otherUserImage : "https://picsum.photos/200"),
                    ),
                    title: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(otherUserName, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                        if (chat.lastMessageTime != null)
                          Text(
                            TimeOfDay.fromDateTime(chat.lastMessageTime!).format(context), 
                            style: TextStyle(color: Colors.grey, fontSize: 12)
                          ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4.0),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              _formatLastMessage(chat.lastMessage),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: chat.unreadCount > 0 ? Colors.black87 : Colors.grey[600], fontWeight: chat.unreadCount > 0 ? FontWeight.bold : FontWeight.normal),
                            ),
                          ),
                          if (chat.unreadCount > 0 && chat.lastMessageSenderId != currentUserId)
                            Container(
                              padding: EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Color(0xFF002F34), shape: BoxShape.circle),
                              child: Text(
                                chat.unreadCount.toString(),
                                style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                              ),
                            ),
                        ],
                      ),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => IndividualChatPage(
                            chatId: chat.id,
                            currentUserId: currentUserId,
                            otherUserId: otherUserId,
                            otherUserName: otherUserName,
                            otherUserImage: otherUserImage,
                            isOnline: true, // simplified for now
                            isProvider: (context.findAncestorStateOfType<_MainNavigationState>())?._isProviderMode ?? false,
                            onOfferAccepted: (offer) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text("Offer accepted! 🎉"), backgroundColor: Colors.green),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  );
                },
              );
            },
          ),
    );
  }
}

class IndividualChatPage extends StatefulWidget {
  final String chatId;
  final String currentUserId;
  final String otherUserId;
  final String otherUserName;
  final String otherUserImage;
  final bool isOnline;
  final String? lastSeen;
  final bool isProvider;
  final Function(Map<String, dynamic>)? onOfferAccepted;

  IndividualChatPage({
    required this.chatId,
    required this.currentUserId,
    required this.otherUserId,
    required this.otherUserName,
    required this.otherUserImage,
    this.isOnline = true,
    this.lastSeen,
    this.isProvider = false,
    this.onOfferAccepted,
  });

  @override
  _IndividualChatPageState createState() => _IndividualChatPageState();
}

class _IndividualChatPageState extends State<IndividualChatPage> {
  final TextEditingController _messageController = TextEditingController();
  final _audioRecorder = AudioRecorder();
  bool _isRecording = false;

  @override
  void initState() {
    super.initState();
    _markAsRead();
  }

  void _markAsRead() {
    FirebaseService().markMessagesAsRead(widget.chatId, widget.currentUserId);
  }

  @override
  void dispose() {
    _messageController.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  void _showImagePreview(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            InteractiveViewer(
              child: Image.network(imageUrl),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton(
                icon: Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showMsgActions(MessageModel msg) {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(Icons.delete, color: Colors.red),
              title: Text("Delete Message", style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.pop(context);
                await FirebaseService().deleteMessage(msg.id);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Message deleted")));
              },
            ),
            ListTile(
              leading: Icon(Icons.forward, color: Color(0xFF002F34)),
              title: Text("Forward Message"),
              onTap: () {
                Navigator.pop(context);
                _showForwardDialog(msg);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showForwardDialog(MessageModel msg) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Forward to..."),
        content: Container(
          width: double.maxFinite,
          child: StreamBuilder<List<ChatModel>>(
            stream: FirebaseService().getUserChats(widget.currentUserId),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return Center(child: CircularProgressIndicator());
              final chats = snapshot.data!.where((c) => c.id != widget.chatId).toList();
              if (chats.isEmpty) return Text("No other active chats found.");
              return ListView.builder(
                shrinkWrap: true,
                itemCount: chats.length,
                itemBuilder: (context, index) {
                  final chat = chats[index];
                  final isP1 = chat.participant1Id == widget.currentUserId;
                  final name = isP1 ? chat.participant2Name : chat.participant1Name;
                  return ListTile(
                    leading: CircleAvatar(backgroundImage: NetworkImage(isP1 ? chat.participant2Image : chat.participant1Image)),
                    title: Text(name),
                    onTap: () async {
                      final newMsg = MessageModel(
                        id: DateTime.now().millisecondsSinceEpoch.toString(),
                        chatId: chat.id,
                        senderId: widget.currentUserId,
                        senderName: widget.isProvider ? 'Freelancer' : 'Client',
                        content: msg.content,
                        type: msg.type,
                        createdAt: DateTime.now(),
                      );
                      await FirebaseService().sendMessage(chat.id, newMsg);
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Message forwarded to $name")));
                    },
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isNotEmpty) {
      final text = _messageController.text.trim();
      _messageController.clear();
      
      final msg = MessageModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        chatId: widget.chatId,
        senderId: widget.currentUserId,
        senderName: widget.isProvider ? 'Freelancer' : 'Client',
        content: text,
        type: 'text',
        createdAt: DateTime.now(),
      );
      
      try {
        await FirebaseService().sendMessage(widget.chatId, msg);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text("Failed to send message: $e"), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _startRecording() async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final config = const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        );
        
        String path = '';
        if (kIsWeb) {
          path = 'voice_note.m4a';
        } else {
          final dir = await getTemporaryDirectory();
          path = '${dir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        }

        await _audioRecorder.start(config, path: path);
        setState(() => _isRecording = true);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Microphone permission denied")));
      }
    } catch (e) {
      debugPrint("Error starting record: $e");
    }
  }

  Future<void> _stopRecording() async {
    try {
      final path = await _audioRecorder.stop();
      setState(() => _isRecording = false);
      if (path != null) {
        _sendVoiceNote(path);
      }
    } catch (e) {
      debugPrint("Error stopping record: $e");
    }
  }

  Future<void> _sendVoiceNote(String path) async {
    setState(() => _isLoading = true); // Need to define _isLoading or use global loading
    try {
      // We need a way to upload local file path to storage
      // On web path is a blob URL, on mobile it's a file path
      String? url;
      if (kIsWeb) {
        // For web, we need to fetch the blob and upload as bytes
        final response = await io.File(path).readAsBytes(); // This might not work on web with File
        // Better way for web: 
        // url = await FirebaseService().uploadVoiceNote(path);
      }
      
      // Let's simplify and use the existing pickAndUploadImage logic idea but for files
      // I'll add a specific method to FirebaseService for uploading from a path
      url = await FirebaseService().uploadFileFromPath(path, 'voice_notes');
      
      if (url != null) {
        final msg = MessageModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          chatId: widget.chatId,
          senderId: widget.currentUserId,
          senderName: widget.isProvider ? 'Freelancer' : 'Client',
          content: url,
          type: 'audio',
          createdAt: DateTime.now(),
        );
        await FirebaseService().sendMessage(widget.chatId, msg);
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error sending voice note: $e")));
    } finally {
       setState(() => _isLoading = false);
    }
  }

  bool _isLoading = false;

  void _showCreateOfferDialog() {
    final titleController = TextEditingController();
    final descController = TextEditingController();
    final priceController = TextEditingController();
    final timeController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Create Custom Offer", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: titleController, decoration: InputDecoration(labelText: "Work Title")),
              SizedBox(height: 10),
              TextField(
                controller: descController, 
                maxLength: 100, 
                maxLines: 2,
                decoration: InputDecoration(labelText: "Description"),
              ),
              SizedBox(height: 10),
              TextField(controller: priceController, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: "Price (PKR)", prefixText: "RS ")),
              SizedBox(height: 10),
              TextField(controller: timeController, decoration: InputDecoration(labelText: "Delivery Time (e.g. 2 Days)")),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (titleController.text.isNotEmpty && priceController.text.isNotEmpty) {
                final content = '${titleController.text}|${descController.text}|${priceController.text}|${timeController.text}|pending';
                final msg = MessageModel(
                  id: DateTime.now().millisecondsSinceEpoch.toString(),
                  chatId: widget.chatId,
                  senderId: widget.currentUserId,
                  senderName: 'Freelancer',
                  content: content,
                  type: 'offer',
                  createdAt: DateTime.now(),
                );
                try {
                  await FirebaseService().sendMessage(widget.chatId, msg);
                  Navigator.pop(context);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed to send offer"), backgroundColor: Colors.red));
                }
              }
            },
            child: Text("Send Offer"),
            style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 1,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Color(0xFF002F34)),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (widget.isProvider)
            TextButton.icon(
              onPressed: _showCreateOfferDialog,
              icon: Icon(Icons.local_offer, color: Color(0xFF002F34)),
              label: Text("Offer", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold, fontSize: 12)),
            ),
        ],
        title: Row(
          children: [
            CircleAvatar(radius: 18, backgroundImage: NetworkImage(widget.otherUserImage.isNotEmpty ? widget.otherUserImage : "https://picsum.photos/200")),
            SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.otherUserName, style: TextStyle(color: Color(0xFF002F34), fontSize: 16, fontWeight: FontWeight.bold)),
                Text(
                  widget.isOnline ? "Online" : "Last seen ${widget.lastSeen ?? 'recently'}", 
                  style: TextStyle(
                    color: widget.isOnline ? Colors.green : Colors.grey, 
                    fontSize: 12
                  )
                ),
              ],
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<MessageModel>>(
              stream: FirebaseService().getChatMessages(widget.chatId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Text("Say hi! 👋", style: TextStyle(color: Colors.grey, fontSize: 16)),
                  );
                }
                
                final messages = snapshot.data!;
                // Mark as read when new messages arrive
                WidgetsBinding.instance.addPostFrameCallback((_) => _markAsRead());
                return ListView.builder(
                  padding: EdgeInsets.all(16),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    var msg = messages[index];
                    bool isMe = msg.senderId == widget.currentUserId;
                    bool isOffer = msg.type == "offer";

                    String title = "";
                    String desc = "";
                    String price = "";
                    String time = "";
                    String status = "pending";

                    if (isOffer) {
                      final parts = msg.content.split('|');
                      if (parts.length >= 5) {
                        title = parts[0];
                        desc = parts[1];
                        price = parts[2];
                        time = parts[3];
                        status = parts[4];
                      }
                    }

                    return GestureDetector(
                      onLongPress: () => _showMsgActions(msg),
                      child: Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: EdgeInsets.only(bottom: 10),
                          padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: isOffer 
                              ? Colors.white 
                              : (isMe ? Colors.green[700] : Colors.white),
                            borderRadius: BorderRadius.circular(15),
                            border: (!isMe || isOffer) ? Border.all(color: Colors.grey[300]!, width: 1) : null,
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: Offset(0, 2))],
                          ),
                          width: isOffer ? MediaQuery.of(context).size.width * 0.7 : null,
                          child: Column(
                            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                            children: [
                              if (msg.type == 'image') ...[
                                GestureDetector(
                                  onTap: () => _showImagePreview(msg.content),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: Image.network(msg.content, height: 200, width: 200, fit: BoxFit.cover),
                                  ),
                                ),
                              ] else if (msg.type == 'video') ...[
                                Container(
                                  padding: EdgeInsets.all(20),
                                  decoration: BoxDecoration(color: Colors.black87, borderRadius: BorderRadius.circular(8)),
                                  child: Column(
                                    children: [
                                      Icon(Icons.play_circle_fill, color: Colors.white, size: 40),
                                      SizedBox(height: 4),
                                      Text("Video Attachment", style: TextStyle(color: Colors.white, fontSize: 10)),
                                    ],
                                  ),
                                ),
                              ] else if (msg.type == 'audio') ...[
                                VoiceMessageBubble(audioUrl: msg.content, isMe: isMe),
                              ] else if (isOffer) ...[
                                Row(
                                  children: [
                                    Icon(Icons.local_offer, color: Color(0xFF002F34), size: 18),
                                    SizedBox(width: 8),
                                    Text("CUSTOM OFFER", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34), fontSize: 12)),
                                  ],
                                ),
                                Divider(),
                                Text(title, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                SizedBox(height: 4),
                                Text(desc, style: TextStyle(color: Colors.grey[700])),
                                SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text("Price: RS $price", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
                                    Text("Time: $time", style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                                  ],
                                ),
                                if (!isMe && status == "pending") ...[
                                  Divider(),
                                  SizedBox(
                                    width: double.infinity,
                                    child: ElevatedButton(
                                      onPressed: () {
                                        // Normally would update Firestore message, omitted for brevity
                                        if (widget.onOfferAccepted != null) {
                                          widget.onOfferAccepted!({
                                            "id": "ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(9)}",
                                            "service": title,
                                            "client": "Current User",
                                            "status": "Pending",
                                            "date": "Today",
                                            "amount": price,
                                          });
                                        }
                                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Offer Accepted!")));
                                      },
                                      child: Text("Accept Offer"),
                                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                                    ),
                                  ),
                                ] else if (status == 'accepted') ...[
                                  Divider(),
                                  Center(child: Text("Accepted ✅", style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold))),
                                ]
                              ] else ...[
                                Text(
                                  msg.content,
                                  style: TextStyle(color: isMe ? Colors.white : Colors.black87),
                                ),
                              ],
                              SizedBox(height: 4),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      TimeOfDay.fromDateTime(msg.createdAt).format(context),
                                      style: TextStyle(color: (isMe && !isOffer) ? Colors.white70 : Colors.black54, fontSize: 10),
                                    ),
                                    if (isMe) ...[
                                      SizedBox(width: 4),
                                      _buildStatusTicks(msg),
                                    ],
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)]),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(Icons.add_circle_outline, color: Color(0xFF002F34)),
                  onPressed: _showAttachmentMenu,
                ),
                Expanded(
                  child: _isRecording
                    ? Row(
                        children: [
                          Icon(Icons.radio_button_on, color: Colors.red, size: 14),
                          SizedBox(width: 6),
                          Text("Recording...", style: TextStyle(color: Colors.red, fontStyle: FontStyle.italic)),
                        ],
                      )
                    : TextField(
                        controller: _messageController,
                        onChanged: (val) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: "Type a message...",
                          border: InputBorder.none,
                        ),
                      ),
                ),
                if (_messageController.text.trim().isNotEmpty && !_isRecording)
                  IconButton(
                    icon: Icon(Icons.send, color: Color(0xFF002F34)),
                    onPressed: _sendMessage,
                  )
                else
                  GestureDetector(
                    onLongPressStart: (_) => _startRecording(),
                    onLongPressEnd: (_) => _stopRecording(),
                    child: Container(
                      padding: EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _isRecording ? Colors.red : Color(0xFF002F34),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        _isRecording ? Icons.stop : Icons.mic,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusTicks(MessageModel msg) {
    if (msg.isRead) {
      return Icon(Icons.done_all, size: 14, color: Colors.blueAccent);
    } else if (msg.isDelivered) {
      return Icon(Icons.done_all, size: 14, color: Colors.white70);
    } else {
      return Icon(Icons.done, size: 14, color: Colors.white70);
    }
  }

  void _showAttachmentMenu() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("Send Attachment", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _attachmentOption(Icons.image, "Image", Colors.purple, () => _sendMedia('image')),
                _attachmentOption(Icons.videocam, "Video", Colors.pink, () => _sendMedia('video')),
                _attachmentOption(Icons.headset, "Audio", Colors.orange, () => _sendMedia('audio')),
                _attachmentOption(Icons.insert_drive_file, "File", Colors.blue, () => _sendMedia('file')),
              ],
            ),
            SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _attachmentOption(IconData icon, String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: () {
        Navigator.pop(context);
        onTap();
      },
      child: Column(
        children: [
          CircleAvatar(radius: 25, backgroundColor: color.withOpacity(0.1), child: Icon(icon, color: color)),
          SizedBox(height: 8),
          Text(label, style: TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  Future<void> _sendMedia(String type) async {
    try {
      String? url = await FirebaseService().pickAndUploadImage('chat_media');
      if (url != null) {
        final msg = MessageModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          chatId: widget.chatId,
          senderId: widget.currentUserId,
          senderName: widget.isProvider ? 'Freelancer' : 'Client',
          content: url,
          type: type,
          createdAt: DateTime.now(),
        );
        await FirebaseService().sendMessage(widget.chatId, msg);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error uploading $type: $e")));
    }
  }
}

class LocationPickerSheet extends StatefulWidget {
  final Function(String) onLocationSelected;
  LocationPickerSheet({required this.onLocationSelected});

  @override
  _LocationPickerSheetState createState() => _LocationPickerSheetState();
}

class _LocationPickerSheetState extends State<LocationPickerSheet> {
  final _searchController = TextEditingController();
  GoogleMapController? _mapController;
  LatLng _currentPosition = LatLng(31.5204, 74.3587); // Default to Lahore
  String _currentAddress = "Loading your location...";
  bool _isLoadingMap = true;
  
  List<String> suggestedLocations = [
    "Gulberg, Lahore",
    "DHA Phase 5, Karachi",
    "F-7, Islamabad",
    "Samanabad, Faisalabad",
    "Cantt, Multan",
    "Peshawar City",
    "Quetta Cantt",
  ];

  @override
  void initState() {
    super.initState();
    _determinePosition();
  }

  Future<void> _determinePosition() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _setAddressAndStopLoading("Location services are disabled.");
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        _setAddressAndStopLoading("Location permissions are denied");
        return;
      }
    }
    
    if (permission == LocationPermission.deniedForever) {
      _setAddressAndStopLoading("Location permissions are permanently denied.");
      return;
    } 

    try {
      Position position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _currentPosition = LatLng(position.latitude, position.longitude);
        _isLoadingMap = false;
      });
      _mapController?.animateCamera(CameraUpdate.newLatLng(_currentPosition));
      _getAddressFromLatLng(_currentPosition);
    } catch(e) {
      _setAddressAndStopLoading("Error getting location");
    }
  }

  void _setAddressAndStopLoading(String address) {
    if (!mounted) return;
    setState(() {
      _currentAddress = address;
      _isLoadingMap = false;
    });
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLoadingMap = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw 'Location services are disabled.';
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw 'Location permissions are denied';
        }
      }

      Position position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 10),
      );
      LatLng newPos = LatLng(position.latitude, position.longitude);
      
      _mapController?.animateCamera(CameraUpdate.newLatLng(newPos));
      setState(() {
        _currentPosition = newPos;
      });
      await _getAddressFromLatLng(newPos);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      setState(() => _isLoadingMap = false);
    }
  }

  Future<void> _getAddressFromLatLng(LatLng position) async {
    try {
      List<Placemark> placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      if (!mounted) return;
      if (placemarks.isNotEmpty) {
        Placemark place = placemarks[0];
        setState(() {
          List<String> addressParts = [];
          if (place.street != null && place.street!.isNotEmpty) addressParts.add(place.street!);
          if (place.subLocality != null && place.subLocality!.isNotEmpty) addressParts.add(place.subLocality!);
          if (place.locality != null && place.locality!.isNotEmpty) addressParts.add(place.locality!);
          
          if (addressParts.isEmpty) {
             _currentAddress = "${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}";
          } else {
             _currentAddress = addressParts.join(', ');
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _currentAddress = "${position.latitude.toStringAsFixed(4)}, ${position.longitude.toStringAsFixed(4)}";
      });
    }
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) return;
    setState(() => _isLoadingMap = true);
    try {
      List<Location> locations = await locationFromAddress(query);
      if (locations.isNotEmpty) {
        LatLng newPos = LatLng(locations[0].latitude, locations[0].longitude);
        _mapController?.animateCamera(CameraUpdate.newLatLng(newPos));
        setState(() {
          _currentPosition = newPos;
        });
        await _getAddressFromLatLng(newPos);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Location not found")));
    } finally {
      if (mounted) setState(() => _isLoadingMap = false);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.9,
      maxChildSize: 0.95,
      minChildSize: 0.5,
      builder: (_, scrollController) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: ListView(
          controller: scrollController,
          children: [
            // Handle Bar
            Center(
              child: Container(
                margin: EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(10)),
              ),
            ),
            
            // Header
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  IconButton(icon: Icon(Icons.close), onPressed: () => Navigator.pop(context)),
                  Text("Select Location", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ],
              ),
            ),

            // Search Bar
            Padding(
              padding: EdgeInsets.all(16),
              child: TextField(
                controller: _searchController,
                onSubmitted: _searchLocation,
                decoration: InputDecoration(
                  hintText: "Search for area, street, city...",
                  prefixIcon: Icon(Icons.search, color: Color(0xFF002F34)),
                  suffixIcon: IconButton(
                    icon: Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                    },
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
            ),

            // The Map Area (Now in the scroll list)
            Container(
              height: 300,
              width: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[300]!),
              ),
              clipBehavior: Clip.hardEdge,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  GoogleMap(
                    initialCameraPosition: CameraPosition(target: _currentPosition, zoom: 14),
                    onMapCreated: (mapController) => _mapController = mapController,
                    myLocationEnabled: true,
                    myLocationButtonEnabled: false,
                    gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>[
                      Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
                    ].toSet(),
                    onCameraIdle: () {
                      _getAddressFromLatLng(_currentPosition);
                    },
                    onCameraMove: (position) {
                      _currentPosition = position.target;
                    },
                  ),
                  // Center Pin
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.location_on, size: 40, color: Colors.red),
                      SizedBox(height: 40),
                    ],
                  ),
                  // Current Location Button
                  Positioned(
                    bottom: 16,
                    right: 16,
                    child: FloatingActionButton(
                      mini: true,
                      heroTag: "loc_btn",
                      backgroundColor: Colors.white,
                      child: _isLoadingMap 
                        ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF002F34))) 
                        : Icon(Icons.my_location, color: Color(0xFF002F34)),
                      onPressed: _getCurrentLocation,
                    ),
                  ),
                ],
              ),
            ),

            // Selected Location Detail Card
            Container(
              margin: EdgeInsets.all(16),
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Selected Location", style: TextStyle(fontSize: 12, color: Colors.grey[600], fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(Icons.location_on, color: Color(0xFF002F34), size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _currentAddress,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed: () {
                        widget.onLocationSelected(_currentAddress);
                        Navigator.pop(context);
                      },
                      child: Text("Confirm Location"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Color(0xFF002F34),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Suggested Locations
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Text("SUGGESTED LOCATIONS", style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey[600])),
            ),
            SizedBox(height: 8),
            ...suggestedLocations.map((loc) => ListTile(
              leading: Icon(Icons.history, color: Colors.grey),
              title: Text(loc),
              onTap: () async {
                _searchController.text = loc;
                _searchLocation(loc);
              },
            )).toList(),
            SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}

class ClientFormPage extends StatefulWidget {
  final Function(Map<String, dynamic>) onComplete;
  ClientFormPage({required this.onComplete});

  @override
  _ClientFormPageState createState() => _ClientFormPageState();
}

class _ClientFormPageState extends State<ClientFormPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Create Client Profile", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        leading: IconButton(icon: Icon(Icons.close), onPressed: () => Navigator.pop(context)),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.grey[200],
                      child: Icon(Icons.person, size: 50, color: Colors.grey),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircleAvatar(radius: 18, backgroundColor: Color(0xFF002F34), child: Icon(Icons.camera_alt, size: 18, color: Colors.white)),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 30),
              _buildLabel("Full Name *"),
              TextFormField(
                controller: _nameController,
                decoration: _buildInputDecoration("Enter your full name"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Email *"),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _buildInputDecoration("Enter your email"),
                validator: (value) {
                  if (value!.isEmpty) return "Required";
                  if (!value.contains('@')) return "Invalid email";
                  return null;
                },
              ),
              SizedBox(height: 20),
              _buildLabel("Password *"),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: _buildInputDecoration("Create a password (min 6 chars)"),
                validator: (value) {
                  if (value!.isEmpty) return "Required";
                  if (value.length < 6) return "Min 6 characters";
                  return null;
                },
              ),
              SizedBox(height: 20),
              _buildLabel("Phone Number *"),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: _buildInputDecoration("e.g. 0300 1234567"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Location / Address *"),
              TextFormField(
                controller: _locationController,
                decoration: _buildInputDecoration("Enter your city or area"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      widget.onComplete({
                        "role": "Client",
                        "fullName": _nameController.text,
                        "email": _emailController.text,
                        "password": _passwordController.text,
                        "phone": _phoneController.text,
                        "location": _locationController.text,
                        "isVerified": false,
                      });
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Creating account...")));
                      Navigator.pop(context);
                    }
                  },
                  child: Text("Register as Client", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
    );
  }

  InputDecoration _buildInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.grey[100],
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }
}

class CreateGigPage extends StatefulWidget {
  final Future<void> Function(Map<String, dynamic>) onComplete;
  final GigModel? existingGig;
  CreateGigPage({required this.onComplete, this.existingGig});

  @override
  _CreateGigPageState createState() => _CreateGigPageState();
}

class _CreateGigPageState extends State<CreateGigPage> {
  int _currentStep = 1;
  bool _isLoading = false;
  final _formKey1 = GlobalKey<FormState>();
  final _formKey2 = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    if (widget.existingGig != null) {
      _titleController.text = widget.existingGig!.title;
      _descriptionController.text = widget.existingGig!.description;
      _servicesController.text = widget.existingGig!.servicesIncluded.join('\n');
      _keywords = List<String>.from(widget.existingGig!.tags);
      _selectedCategory = widget.existingGig!.category;
      _selectedSubCategory = widget.existingGig!.subcategory;
      _priceController.text = widget.existingGig!.basicPackage.price.toStringAsFixed(0);
      _deliveryTimeController.text = widget.existingGig!.basicPackage.deliveryDays.toString();
      _uploadedImages = List<String>.from(widget.existingGig!.images);
    }
  }

  // Step 1 Controllers
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _servicesController = TextEditingController();
  final TextEditingController _keywordController = TextEditingController();

  final List<String> _allCategories = [
    "Plumber", "Electrician", "Carpenter", "Painter", "Beautician", "Tutors", "Mechanics", "AC & Appliances", "Cleaning & Pest Control",
    "Website & App Dev", "Graphics Design", "Digital Marketing", "Video & Content",
    "Tutoring & Classes", "Photography", "Tailoring & Boutique", "Auto Repair",
    "Delivery & Courier",
  ];

  final Map<String, List<String>> _subCategoryMap = {
    "Plumber": ["Pipe Leakages", "Tap Repair", "Washroom Fitting", "Kitchen Fitting", "Tank Cleaning", "Drainage Repair"],
    "Electrician": ["House Wiring", "Switchboards", "Fan Repair", "Appliance Repair", "UPS/Solar Setup", "Safety Check"],
    "Carpenter": ["Furniture Repair", "Door Fixing", "New Furniture", "Wood Polishing", "Cabinet Making", "Lock Fixing"],
    "Painter": ["Wall Paint", "Furniture Polish", "Exterior Paint", "Texture", "Wood Polish", "Wall Scraping"],
    "Beautician": ["Bridal Makeup", "Party Makeup", "Facial", "Hair Styling", "Nail Art", "Mehndi"],
    "Tutors": ["Quran Tutor", "Home Tutor", "English Speaking", "IELTS/PTE", "Math & Physics"],
    "Mechanics": ["Auto Repair", "Car Mechanic", "Bike Mechanic", "Water Motor Mechanic", "Electric Motor", "Generator Mechanic"],
    "AC & Appliances": ["AC Service", "Fridge Repair", "Washing Machine", "Microwave", "Water Dispenser", "Deep Freezer"],
    "Cleaning & Pest Control": ["Home Deep Cleaning", "Carpet Wash", "Sofa Cleaning", "Pest Control", "Water Tank Cleaning"],
    "Website & App Dev": ["WordPress", "Flutter Apps", "Web Development", "E-commerce", "UI/UX Design", "Bug Fixing"],
    "Graphics Design": ["YouTube Thumbnails", "Social Media", "Logo Design", "Canva", "Photoshop", "Illustrator"],
    "Digital Marketing": ["SEO", "Social Media Ads", "Facebook Ads", "Google Ads", "Content Writing"],
    "Video & Content": ["Video Editing", "CapCut", "Reels", "Voice Over", "Animation"],
    "Tutoring & Classes": ["Korean Language", "English", "Math", "Statistics", "Quran/Islamiyat"],
    "Photography": ["Event Photography", "Wedding Vlogs", "Birthday", "Portrait", "Product Shoot"],
    "Tailoring & Boutique": ["Custom Stitching", "Alteration", "Designer Dresses", "Embroidery"],
    "Auto Repair": ["Car Mechanic", "Bike Mechanic", "Oil Change", "Tire Service", "Engine Diagnostics"],
    "Delivery & Courier": ["Parcel Delivery", "Documents", "Heavy Items", "Same Day"],
  };

  String _selectedCategory = "";
  String _selectedSubCategory = "";
  List<String> _keywords = [];

  // Step 2 Controllers
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _deliveryTimeController = TextEditingController();
  List<String> _uploadedImages = [];

  void _addKeyword() {
    if (_keywordController.text.isNotEmpty && _keywords.length < 5) {
      setState(() {
        _keywords.add(_keywordController.text.trim());
        _keywordController.clear();
      });
    }
  }

  void _removeKeyword(String keyword) {
    setState(() {
      _keywords.remove(keyword);
    });
  }

  Future<void> _pickAndAddImage() async {
    setState(() => _isLoading = true);
    try {
      final String? url = await FirebaseService().pickAndUploadImage('gigs');
      if (url != null) {
        setState(() {
          _uploadedImages.add(url);
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Upload failed. Please check your internet or Firebase Storage rules."), backgroundColor: Colors.orange),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error picking image: $e"), backgroundColor: Colors.red),
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 16, horizontal: 24),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
      ),
      child: Row(
        children: [
          _buildStepCircle(1, "Overview"),
          Expanded(child: Container(height: 2, color: _currentStep >= 2 ? Color(0xFF002F34) : Colors.grey[300])),
          _buildStepCircle(2, "Images"),
          Expanded(child: Container(height: 2, color: _currentStep >= 3 ? Color(0xFF002F34) : Colors.grey[300])),
          _buildStepCircle(3, "Publish"),
        ],
      ),
    );
  }

  Widget _buildStepCircle(int step, String label) {
    bool isActive = _currentStep >= step;
    bool isCurrent = _currentStep == step;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: isActive ? Color(0xFF002F34) : Colors.grey[300],
            shape: BoxShape.circle,
            border: isCurrent ? Border.all(color: Colors.green, width: 3) : null,
          ),
          child: Center(
            child: isActive && _currentStep > step
              ? Icon(Icons.check, color: Colors.white, size: 20)
              : Text(
                  "$step",
                  style: TextStyle(
                    color: isActive ? Colors.white : Colors.grey[600],
                    fontWeight: FontWeight.bold,
                  ),
                ),
          ),
        ),
        SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isCurrent ? Color(0xFF002F34) : Colors.grey[600],
            fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
          ),
        ),
      ],
    );
  }

  Widget _buildStep1() {
    return Form(
      key: _formKey1,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Let's get started!",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF002F34)),
            ),
            SizedBox(height: 8),
            Text(
              "Describe what you're offering to clients",
              style: TextStyle(fontSize: 16, color: Colors.grey[600]),
            ),
            SizedBox(height: 30),

            _buildLabel("Gig Title *"),
            TextFormField(
              controller: _titleController,
              maxLength: 80,
              decoration: InputDecoration(
                hintText: "e.g. I will fix your AC in 2 hours",
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                counterText: "${_titleController.text.length}/80",
              ),
              validator: (value) => value!.isEmpty ? "Gig title is required" : null,
              onChanged: (value) => setState(() {}),
            ),
            SizedBox(height: 24),

            _buildLabel("Category *"),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  hint: Text("Select a category"),
                  value: (_allCategories.contains(_selectedCategory)) ? _selectedCategory : null,
                  items: _allCategories.map((cat) => DropdownMenuItem(
                    value: cat,
                    child: Text(cat),
                  )).toList(),
                  onChanged: (val) {
                    setState(() {
                      _selectedCategory = val!;
                      _selectedSubCategory = ""; // Reset subcategory when category changes
                    });
                  },
                ),
              ),
            ),
            if (_selectedCategory.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 8, left: 12),
                child: Text("Please select a category", style: TextStyle(color: Colors.red, fontSize: 12)),
              ),
            
            if (_selectedCategory.isNotEmpty) ...[
              SizedBox(height: 24),
              _buildLabel("Sub Category *"),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    hint: Text("Select a sub category"),
                    value: ((_subCategoryMap[_selectedCategory] ?? []).contains(_selectedSubCategory)) ? _selectedSubCategory : null,
                    items: (_subCategoryMap[_selectedCategory] ?? []).map((sub) => DropdownMenuItem(
                      value: sub,
                      child: Text(sub),
                    )).toList(),
                    onChanged: (val) => setState(() => _selectedSubCategory = val!),
                  ),
                ),
              ),
              if (_selectedSubCategory.isEmpty)
                Padding(
                  padding: EdgeInsets.only(top: 8, left: 12),
                  child: Text("Please select a sub category", style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
            ],
            SizedBox(height: 24),

            _buildLabel("Description *"),
            TextFormField(
              controller: _descriptionController,
              maxLines: 5,
              maxLength: 1200,
              decoration: InputDecoration(
                hintText: "Describe your service in detail...",
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              validator: (value) => value!.isEmpty ? "Description is required" : null,
            ),
            SizedBox(height: 24),

            _buildLabel("Services Included *"),
            TextFormField(
              controller: _servicesController,
              maxLines: 3,
              decoration: InputDecoration(
                hintText: "List the services you provide (one per line)...\ne.g. AC Installation\nAC Repair\nGas Refilling",
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              validator: (value) => value!.isEmpty ? "Please list your services" : null,
            ),
            SizedBox(height: 24),

            _buildLabel("Keywords/Tags (Max 5)"),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _keywordController,
                    decoration: InputDecoration(
                      hintText: "e.g. AC Repair, Fast Service",
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                    ),
                    onSubmitted: (_) => _addKeyword(),
                  ),
                ),
                SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _keywords.length < 5 ? _addKeyword : null,
                  child: Text("Add"),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF002F34),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _keywords.map((kw) => Chip(
                label: Text(kw),
                deleteIcon: Icon(Icons.close, size: 18),
                onDeleted: () => _removeKeyword(kw),
                backgroundColor: Color(0xFF002F34).withOpacity(0.1),
              )).toList(),
            ),
            if (_keywords.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text("Add at least 1 keyword", style: TextStyle(color: Colors.red[300], fontSize: 12)),
              ),
            SizedBox(height: 40),

            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton(
                onPressed: () {
                  if (_formKey1.currentState!.validate() && 
                      _selectedCategory.isNotEmpty && 
                      _selectedSubCategory.isNotEmpty && 
                      _keywords.isNotEmpty) {
                    setState(() => _currentStep = 2);
                  }
                },
                child: Text("Save & Continue", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Color(0xFF002F34),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep2() {
    return Form(
      key: _formKey2,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Showcase your service",
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF002F34)),
            ),
            SizedBox(height: 8),
            Text(
              "Add images and set your pricing",
              style: TextStyle(fontSize: 16, color: Colors.grey[600]),
            ),
            SizedBox(height: 30),

            _buildLabel("Gig Images"),
            Container(
              height: 120,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  if (_uploadedImages.isEmpty)
                    InkWell(
                      onTap: _isLoading ? null : _pickAndAddImage,
                      child: Container(
                        width: 120,
                        margin: EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[300]!, style: BorderStyle.solid),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _isLoading 
                              ? CircularProgressIndicator(color: Color(0xFF002F34))
                              : Icon(Icons.add_photo_alternate, size: 40, color: Color(0xFF002F34)),
                            SizedBox(height: 8),
                            Text(_isLoading ? "Uploading..." : "Add Photo", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                          ],
                        ),
                      ),
                    ),
                  ..._uploadedImages.map((img) => Stack(
                    children: [
                      Container(
                        width: 120,
                        height: 120,
                        margin: EdgeInsets.only(right: 12),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          image: DecorationImage(
                            image: NetworkImage(img),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 16,
                        child: InkWell(
                          onTap: () => setState(() => _uploadedImages.remove(img)),
                          child: Container(
                            padding: EdgeInsets.all(4),
                            decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                            child: Icon(Icons.close, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  )).toList(),
                  if (_uploadedImages.isNotEmpty && _uploadedImages.length < 5)
                    InkWell(
                      onTap: _isLoading ? null : _pickAndAddImage,
                      child: Container(
                        width: 120,
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey[300]!),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            _isLoading 
                              ? CircularProgressIndicator(color: Color(0xFF002F34))
                              : Icon(Icons.add, size: 30, color: Color(0xFF002F34)),
                            Text(_isLoading ? "..." : "Add More", style: TextStyle(fontSize: 12, color: Colors.grey[600])),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Text("Max 5 images, first image is the cover", style: TextStyle(fontSize: 12, color: Colors.grey)),
            SizedBox(height: 30),

            _buildLabel("Starting Price (PKR) *"),
            TextFormField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: "e.g. 1000",
                prefixText: "RS ",
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              validator: (value) => value!.isEmpty ? "Price is required" : null,
            ),
            SizedBox(height: 24),

            _buildLabel("Delivery Time *"),
            TextFormField(
              controller: _deliveryTimeController,
              decoration: InputDecoration(
                hintText: "e.g. 2 Days, 1 Week",
                filled: true,
                fillColor: Colors.grey[100],
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
              ),
              validator: (value) => value!.isEmpty ? "Delivery time is required" : null,
            ),
            SizedBox(height: 40),

            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _currentStep = 1),
                    child: Text("Back"),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Color(0xFF002F34),
                      side: BorderSide(color: Color(0xFF002F34)),
                      padding: EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      if (_formKey2.currentState!.validate()) {
                        setState(() => _currentStep = 3);
                      }
                    },
                    child: Text("Save & Continue", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF002F34),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStep3() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Almost there!",
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF002F34)),
          ),
          SizedBox(height: 8),
          Text(
            "Review your gig before publishing",
            style: TextStyle(fontSize: 16, color: Colors.grey[600]),
          ),
          SizedBox(height: 30),

          Container(
            padding: EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_uploadedImages.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.network(
                      _uploadedImages.first,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                if (_uploadedImages.isNotEmpty) SizedBox(height: 16),

                Text(
                  _titleController.text,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34)),
                ),
                SizedBox(height: 8),

                Row(
                  children: [
                    Icon(Icons.category, size: 16, color: Colors.grey),
                    SizedBox(width: 4),
                    Text(_selectedCategory, style: TextStyle(color: Colors.grey[700])),
                  ],
                ),
                SizedBox(height: 16),

                Text("Description", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                SizedBox(height: 4),
                Text(_descriptionController.text, style: TextStyle(color: Colors.grey[700])),
                SizedBox(height: 16),

                Text("Services", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                SizedBox(height: 4),
                Text(_servicesController.text, style: TextStyle(color: Colors.grey[700])),
                SizedBox(height: 16),

                Text("Keywords", style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  children: _keywords.map((kw) => Chip(
                    label: Text(kw, style: TextStyle(fontSize: 10)),
                    backgroundColor: Color(0xFF002F34).withOpacity(0.1),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: EdgeInsets.zero,
                  )).toList(),
                ),
                SizedBox(height: 16),
                Divider(),
                SizedBox(height: 8),

                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Starting Price", style: TextStyle(fontSize: 12, color: Colors.grey)),
                        Text("RS ${_priceController.text}", style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text("Delivery", style: TextStyle(fontSize: 12, color: Colors.grey)),
                        Text(_deliveryTimeController.text, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(height: 30),

          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.blue.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, color: Colors.blue),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Once published, your gig will be visible to all clients. You can edit it anytime from your dashboard.",
                    style: TextStyle(color: Colors.blue[800], fontSize: 13),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 40),

          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() => _currentStep = 2),
                  child: Text("Back"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Color(0xFF002F34),
                    side: BorderSide(color: Color(0xFF002F34)),
                    padding: EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
              SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : () async {
                    setState(() => _isLoading = true);
                    try {
                      await widget.onComplete({
                        "title": _titleController.text,
                        "description": _descriptionController.text,
                        "category": _selectedCategory,
                        "subcategory": _selectedSubCategory,
                        "services": _servicesController.text,
                        "keywords": _keywords,
                        "images": _uploadedImages.isEmpty
                          ? ["https://picsum.photos/400"]
                          : _uploadedImages,
                        "price": _priceController.text,
                        "deliveryTime": _deliveryTimeController.text,
                        "createdAt": DateTime.now().toIso8601String(),
                        "status": "Active",
                      });
                      if (mounted) Navigator.pop(context);
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text("Failed to publish gig: $e"), backgroundColor: Colors.red),
                        );
                      }
                    } finally {
                      if (mounted) setState(() => _isLoading = false);
                    }
                  },
                  icon: _isLoading ? SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Icon(widget.existingGig != null ? Icons.save : Icons.rocket_launch),
                  label: Text(_isLoading ? (widget.existingGig != null ? "Updating..." : "Publishing...") : (widget.existingGig != null ? "Update Gig" : "Publish Gig"), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 16),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34), fontSize: 14)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("Create New Gig", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: Color(0xFF002F34)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          _buildStepIndicator(),
          Expanded(
            child: _currentStep == 1
              ? _buildStep1()
              : _currentStep == 2
                ? _buildStep2()
                : _buildStep3(),
          ),
        ],
      ),
    );
  }
}

class FreelancerFormPage extends StatefulWidget {
  final Function(Map<String, dynamic>) onComplete;
  FreelancerFormPage({required this.onComplete});

  @override
  _FreelancerFormPageState createState() => _FreelancerFormPageState();
}

class _FreelancerFormPageState extends State<FreelancerFormPage> {
  final _formKey = GlobalKey<FormState>();
  String _selectedService = "";
  final TextEditingController _serviceController = TextEditingController();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _qualificationsController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  final List<String> _allServices = [
    // Home & Maintenance Services (Ghareloo Khidmaat)
    "Plumber", "Electrician", "Carpenter", "Painter", "AC & Appliance Technician", "Cleaning & Pest Control",
    // IT & Digital Marketing
    "Website & App Developer", "Graphics Designer", "Digital Marketer", "Video Editor & Content Creator",
    // Personal & Professional
    "Tutor / Teacher", "Photographer", "Tailor / Boutique Designer",
    // Logistics
    "Auto Mechanic", "Delivery / Courier Service",
    // Sub-services for more specific selection
    "Pipe Leakages", "House Wiring", "AC Service", "Furniture Repair", "Wall Paint",
    "WordPress Developer", "YouTube Thumbnail Designer", "SEO Expert", "Video Editor",
    "Korean Language Tutor", "Event Photographer", "Custom Stitching Expert",
  ];

  Widget _buildServiceSearchField() {
    return Column(
      children: [
        TextFormField(
          controller: _serviceController,
          decoration: _buildInputDecoration("Search and select your service (e.g. Car Mechanic)").copyWith(
            suffixIcon: Icon(Icons.search, color: Color(0xFF002F34)),
          ),
          onChanged: (value) {
            setState(() {
              _selectedService = ""; 
            });
          },
          validator: (value) => _selectedService.isEmpty ? "Please select a service from the list" : null,
        ),
        if (_serviceController.text.isNotEmpty && _selectedService.isEmpty)
          Container(
            margin: EdgeInsets.only(top: 4),
            constraints: BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 4)],
            ),
            child: ListView(
              shrinkWrap: true,
              children: _allServices
                  .where((s) => s.toLowerCase().contains(_serviceController.text.toLowerCase()))
                  .map((s) => ListTile(
                        title: Text(s),
                        onTap: () {
                          setState(() {
                            _selectedService = s;
                            _serviceController.text = s;
                          });
                        },
                      ))
                  .toList(),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Become a Freelancer", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        leading: IconButton(icon: Icon(Icons.close), onPressed: () => Navigator.pop(context)),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 50,
                      backgroundColor: Colors.grey[200],
                      child: Icon(Icons.person, size: 50, color: Colors.grey),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: CircleAvatar(radius: 18, backgroundColor: Color(0xFF002F34), child: Icon(Icons.camera_alt, size: 18, color: Colors.white)),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 30),
              _buildLabel("Email *"),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _buildInputDecoration("Enter your email"),
                validator: (value) {
                  if (value!.isEmpty) return "Required";
                  if (!value.contains('@')) return "Invalid email";
                  return null;
                },
              ),
              SizedBox(height: 20),
              _buildLabel("Password *"),
              TextFormField(
                controller: _passwordController,
                obscureText: true,
                decoration: _buildInputDecoration("Create a password (min 6 chars)"),
                validator: (value) {
                  if (value!.isEmpty) return "Required";
                  if (value.length < 6) return "Min 6 characters";
                  return null;
                },
              ),
              SizedBox(height: 20),
              _buildLabel("First Name *"),
              TextFormField(
                controller: _firstNameController,
                decoration: _buildInputDecoration("Enter your first name"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Last Name *"),
              TextFormField(
                controller: _lastNameController,
                decoration: _buildInputDecoration("Enter your last name"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Phone Number *"),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: _buildInputDecoration("e.g. 0300 1234567"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Location / Address *"),
              TextFormField(
                controller: _locationController,
                decoration: _buildInputDecoration("Enter your city or area"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Which service do you provide? *"),
              _buildServiceSearchField(),
              SizedBox(height: 20),
              _buildLabel("Qualifications / Skills *"),
              TextFormField(
                controller: _qualificationsController,
                maxLines: 2,
                maxLength: 600,
                decoration: _buildInputDecoration("e.g. Master Electrician, 5 years experience"),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Service Description *"),
              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                maxLength: 1200,
                decoration: InputDecoration(
                  labelText: 'bulalo',
                  labelStyle: TextStyle(fontSize: 12),
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                  contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
                validator: (value) => value!.isEmpty ? "Required" : null,
              ),
              SizedBox(height: 20),
              _buildLabel("Certificates (Optional)"),
              TextFormField(
                decoration: _buildInputDecoration("Link to certificates or title"),
              ),
              SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      widget.onComplete({
                        "role": "Freelancer",
                        "fullName": "${_firstNameController.text} ${_lastNameController.text}",
                        "email": _emailController.text,
                        "password": _passwordController.text,
                        "phone": _phoneController.text,
                        "location": _locationController.text,
                        "service": _selectedService,
                        "qualifications": _qualificationsController.text,
                        "description": _descriptionController.text,
                        "isVerified": false,
                      });
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Creating account...")));
                      Navigator.pop(context);
                    }
                  },
                  child: Text("Create Profile", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
    );
  }

  InputDecoration _buildInputDecoration(String hint) {
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: Colors.grey[100],
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    );
  }
}

class EditProfilePage extends StatefulWidget {
  final UserModel user;
  EditProfilePage({required this.user});

  @override
  _EditProfilePageState createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _nameController;
  late TextEditingController _descController;
  late TextEditingController _rateController;
  late TextEditingController _qualController;
  String? _profileImageUrl;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.user.fullName);
    _descController = TextEditingController(text: widget.user.description);
    _rateController = TextEditingController(text: widget.user.hourlyRate?.toString() ?? "");
    _qualController = TextEditingController(text: widget.user.qualifications ?? "");
    _profileImageUrl = widget.user.profileImage;
  }

  Future<void> _pickImage() async {
    setState(() => _isLoading = true);
    try {
      final url = await FirebaseService().pickAndUploadImage('profiles');
      if (url != null) {
        setState(() => _profileImageUrl = url);
      }
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _saveProfile() async {
    setState(() => _isLoading = true);
    try {
      await FirebaseService().updateProfile(widget.user.uid, {
        'fullName': _nameController.text.trim(),
        'description': _descController.text.trim(),
        'hourlyRate': double.tryParse(_rateController.text.trim()),
        'qualifications': _qualController.text.trim(),
        'profileImage': _profileImageUrl,
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Profile updated!"), backgroundColor: Colors.green));
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("Edit Profile", style: TextStyle(color: Color(0xFF002F34))),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: IconThemeData(color: Color(0xFF002F34)),
      ),
      body: _isLoading 
        ? Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                GestureDetector(
                  onTap: _pickImage,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 60,
                        backgroundColor: Colors.grey[200],
                        backgroundImage: _profileImageUrl != null ? NetworkImage(_profileImageUrl!) : null,
                        child: _profileImageUrl == null ? Icon(Icons.person, size: 60, color: Colors.grey) : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: EdgeInsets.all(8),
                          decoration: BoxDecoration(color: Color(0xFF002F34), shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                          child: Icon(Icons.camera_alt, color: Colors.white, size: 20),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 30),
                TextField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: "Full Name",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person),
                  ),
                ),
                if (widget.user.isFreelancer) ...[
                  SizedBox(height: 20),
                  TextField(
                    controller: _rateController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: "Hourly Rate (RS)",
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.payments),
                    ),
                  ),
                  SizedBox(height: 20),
                  TextField(
                    controller: _qualController,
                    decoration: InputDecoration(
                      labelText: "Qualifications / Certificates",
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.school),
                    ),
                  ),
                ],
                SizedBox(height: 20),
                TextField(
                  controller: _descController,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: "Description",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.description),
                  ),
                ),
                SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  height: 55,
                  child: ElevatedButton(
                    onPressed: _saveProfile,
                    child: Text("Save Changes", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF002F34),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ),
              ],
            ),
          ),
    );
  }
}

class VoiceMessageBubble extends StatefulWidget {
  final String audioUrl;
  final bool isMe;

  const VoiceMessageBubble({Key? key, required this.audioUrl, required this.isMe}) : super(key: key);

  @override
  _VoiceMessageBubbleState createState() => _VoiceMessageBubbleState();
}

class _VoiceMessageBubbleState extends State<VoiceMessageBubble> {
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;

  @override
  void initState() {
    super.initState();
    
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlaying = state == PlayerState.playing;
        });
      }
    });

    _audioPlayer.onDurationChanged.listen((newDuration) {
      if (mounted) {
        setState(() {
          _duration = newDuration;
        });
      }
    });

    _audioPlayer.onPositionChanged.listen((newPosition) {
      if (mounted) {
        setState(() {
          _position = newPosition;
        });
      }
    });

    _audioPlayer.onPlayerComplete.listen((event) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
        _audioPlayer.stop();
      }
    });
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    String twoDigits(int n) => n.toString().padLeft(2, "0");
    String twoDigitMinutes = twoDigits(d.inMinutes.remainder(60));
    String twoDigitSeconds = twoDigits(d.inSeconds.remainder(60));
    return "$twoDigitMinutes:$twoDigitSeconds";
  }

  @override
  Widget build(BuildContext context) {
    Color contentColor = widget.isMe ? Colors.white : Colors.black87;
    
    return Container(
      width: 240, // Increased width for better look
      padding: EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                icon: Icon(
                  _isPlaying ? Icons.pause : Icons.play_arrow, // Using cleaner icons
                  color: contentColor,
                  size: 30,
                ),
                padding: EdgeInsets.zero,
                constraints: BoxConstraints(),
                onPressed: () async {
                  try {
                    if (_isPlaying) {
                      await _audioPlayer.pause();
                    } else {
                      if (_position == Duration.zero) {
                        await _audioPlayer.play(UrlSource(widget.audioUrl));
                      } else {
                        await _audioPlayer.resume();
                      }
                    }
                  } catch (e) {
                    debugPrint("Audio error: $e");
                  }
                },
              ),
              Expanded(
                child: SliderTheme(
                  data: SliderThemeData(
                    thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7),
                    overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
                    trackHeight: 3,
                    thumbColor: Colors.white,
                    activeTrackColor: Colors.white,
                    inactiveTrackColor: Colors.white.withOpacity(0.3),
                  ),
                  child: Slider(
                    value: _position.inSeconds.toDouble().clamp(0.0, _duration.inSeconds.toDouble() > 0 ? _duration.inSeconds.toDouble() : 1.0),
                    min: 0,
                    max: _duration.inSeconds.toDouble() > 0 ? _duration.inSeconds.toDouble() : 1.0,
                    onChanged: (value) async {
                      final position = Duration(seconds: value.toInt());
                      await _audioPlayer.seek(position);
                    },
                  ),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(_position),
                  style: TextStyle(color: contentColor, fontSize: 11, fontWeight: FontWeight.w500),
                ),
                Text(
                  _formatDuration(_duration),
                  style: TextStyle(color: contentColor, fontSize: 11, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
