import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import '../models/user_model.dart';
import '../main.dart';

class CreateAccountPage extends StatefulWidget {
  final Function(Map<String, dynamic>) onComplete;
  final String role;

  CreateAccountPage({required this.onComplete, required this.role});

  @override
  _CreateAccountPageState createState() => _CreateAccountPageState();
}

class _CreateAccountPageState extends State<CreateAccountPage> {
  final _formKey = GlobalKey<FormState>();

  final List<String> _serviceCategories = [
    'Electrician',
    'Plumber',
    'Mechanics',
    'Beautician',
    'Tutor',
    'Painter',
    'Carpenter',
    'AC Technician',
    'Driver',
    'Photographer',
    'Cook',
    'Security Guard',
    'Gardener',
    'Cleaner',
    'Tailor',
    'Web Developer',
    'Graphic Designer',
    'Mobile Repair',
    'Event Planner',
    'CCTV Installer',
    'Computer Repair',
    'Laundry',
    'Pest Control',
    'Mason',
    'Welder',
    'TV Repair',
    'Refrigerator Repair',
    'Plumber Assistant',
    'Carpet Cleaner',
  ];

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _locationController = TextEditingController();
  final _serviceController = TextEditingController();
  final _skillsController = TextEditingController();
  final _hourlyRateController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _profileImageController = TextEditingController(text: '');

  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Passwords do not match"), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _isLoading = true);

    final data = {
      'role': widget.role == 'freelancer' ? 'Freelancer' : 'Client',
      'fullName': "${_firstNameController.text.trim()} ${_lastNameController.text.trim()}",
      'email': _emailController.text.trim(),
      'phone': _phoneController.text.trim(),
      'password': _passwordController.text,
      'location': _locationController.text.trim().isEmpty ? 'Not specified' : _locationController.text.trim(),
      'profileImage': _profileImageController.text.trim(),
    };

    if (widget.role == 'freelancer') {
      data['service'] = _serviceController.text.trim();
      data['skills'] = _skillsController.text.trim();
      data['hourlyRate'] = _hourlyRateController.text.trim();
      data['description'] = _descriptionController.text.trim();
    }

    widget.onComplete(data);
    Navigator.pop(context);

    setState(() => _isLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    final bool isFreelancer = widget.role == 'freelancer';

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(isFreelancer ? "Join as Freelancer" : "Join as Client", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.close, color: Color(0xFF002F34)),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: _isLoading ? null : () async {
                        setState(() => _isLoading = true);
                        final url = await FirebaseService().pickAndUploadImage('profiles');
                        if (url != null) {
                          setState(() {
                            _profileImageController.text = url;
                          });
                        }
                        setState(() => _isLoading = false);
                      },
                      child: Stack(
                        children: [
                          CircleAvatar(
                            radius: 50,
                            backgroundColor: Colors.grey[200],
                            backgroundImage: _profileImageController.text.isNotEmpty ? NetworkImage(_profileImageController.text) : null,
                            child: _isLoading 
                                ? CircularProgressIndicator(color: Color(0xFF002F34)) 
                                : (_profileImageController.text.isEmpty ? Icon(Icons.person, size: 50, color: Colors.grey) : null),
                          ),
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: Color(0xFF002F34),
                              child: Icon(Icons.camera_alt, color: Colors.white, size: 16),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 8),
                    Text("Tap to change photo", style: TextStyle(fontSize: 12, color: Colors.grey)),
                  ],
                ),
              ),
              SizedBox(height: 24),
              Text("Create Account", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
              SizedBox(height: 8),
              Text("Fill in your details to get started", style: TextStyle(fontSize: 16, color: Colors.grey[600])),
              SizedBox(height: 24),
              _buildLabel("First Name *"),
              TextFormField(
                controller: _firstNameController,
                decoration: _buildInputDecoration("Enter first name"),
                validator: (value) => value!.isEmpty ? "First name is required" : null,
              ),
              SizedBox(height: 16),
              _buildLabel("Last Name *"),
              TextFormField(
                controller: _lastNameController,
                decoration: _buildInputDecoration("Enter last name"),
                validator: (value) => value!.isEmpty ? "Last name is required" : null,
              ),
              SizedBox(height: 16),
              _buildLabel("Email *"),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _buildInputDecoration("Enter your email"),
                validator: (value) {
                  if (value!.isEmpty) return "Email is required";
                  if (!value.contains('@')) return "Invalid email format";
                  return null;
                },
              ),
              SizedBox(height: 16),
              _buildLabel("Phone *"),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: _buildInputDecoration("Enter phone number"),
                validator: (value) => value!.isEmpty ? "Phone is required" : null,
              ),
              SizedBox(height: 16),
              _buildLabel("Location *"),
              TextFormField(
                controller: _locationController,
                decoration: _buildInputDecoration("Enter your city / area"),
                validator: (value) => value!.trim().isEmpty ? "Location is required" : null,
              ),
              if (isFreelancer) ...[
                SizedBox(height: 16),
                _buildLabel("Service Category *"),
                FormField<String>(
                  validator: (value) {
                    final selected = _serviceController.text.trim();
                    return selected.isEmpty ? "Service category is required" : null;
                  },
                  builder: (FormFieldState<String> state) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownMenu<String>(
                          controller: _serviceController,
                          enableSearch: true,
                          requestFocusOnTap: true,
                          expandedInsets: EdgeInsets.zero,
                          label: const Text("Search or select category"),
                          dropdownMenuEntries: _serviceCategories.map<DropdownMenuEntry<String>>((String value) {
                            return DropdownMenuEntry<String>(value: value, label: value);
                          }).toList(),
                          onSelected: (value) {
                            state.didChange(value);
                          },
                          inputDecorationTheme: InputDecorationTheme(
                            filled: true,
                            fillColor: Colors.grey[100],
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                        if (state.hasError)
                          Padding(
                            padding: const EdgeInsets.only(left: 12, top: 6),
                            child: Text(state.errorText!, style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                          ),
                      ],
                    );
                  },
                ),
                SizedBox(height: 16),
                _buildLabel("Skills"),
                TextFormField(
                  controller: _skillsController,
                  decoration: _buildInputDecoration("e.g. Wiring, Pipe fitting"),
                ),
                SizedBox(height: 16),
                _buildLabel("Hourly Rate (Rs) *"),
                TextFormField(
                  controller: _hourlyRateController,
                  keyboardType: TextInputType.number,
                  decoration: _buildInputDecoration("e.g. 500"),
                  validator: (value) {
                    if (value!.trim().isEmpty) return "Hourly rate is required";
                    if (double.tryParse(value.trim()) == null) return "Enter a valid number";
                    return null;
                  },
                ),
                SizedBox(height: 16),
                _buildLabel("Description *"),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 3,
                  maxLength: 1200,
                  decoration: _buildInputDecoration("Describe your services and experience (max 1200 chars)"),
                  validator: (value) {
                    if (value!.trim().isEmpty) return "Description is required";
                    if (value.trim().length > 1200) return "Max 1200 characters allowed";
                    return null;
                  },
                ),
              ],
              SizedBox(height: 16),
              _buildLabel("Password *"),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _buildInputDecoration("Enter password").copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (value) {
                  if (value!.isEmpty) return "Password is required";
                  if (value.length < 6) return "Min 6 characters";
                  return null;
                },
              ),
              SizedBox(height: 16),
              _buildLabel("Confirm Password *"),
              TextFormField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: _buildInputDecoration("Confirm password").copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(_obscureConfirmPassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                  ),
                ),
                validator: (value) {
                  if (value!.isEmpty) return "Please confirm password";
                  return null;
                },
              ),
              SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading
                      ? CircularProgressIndicator(color: Colors.white)
                      : Text("Create Account", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(0xFF002F34),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
              SizedBox(height: 24),
              Center(
                child: TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (context) => AuthPage(role: widget.role, isLogin: true, onComplete: widget.onComplete))),
                  child: Text("Already have an account? Log in", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(padding: const EdgeInsets.only(bottom: 8.0), child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))));
  }

  InputDecoration _buildInputDecoration(String hint) {
    return InputDecoration(hintText: hint, filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none), contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12));
  }
}

class AuthPage extends StatefulWidget {
  final String role;
  final bool isLogin;
  final Function(Map<String, dynamic>) onComplete;

  AuthPage({required this.role, this.isLogin = false, required this.onComplete});

  @override
  _AuthPageState createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FirebaseService _firebaseService = FirebaseService();
  bool _isLoading = false;
  bool _obscurePassword = true;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLoading = true);
    try {
      final firebaseService = FirebaseService();
      if (widget.isLogin) {
        UserModel? user = await _firebaseService.signIn(_emailController.text.trim(), _passwordController.text);
        if (user != null) {
          widget.onComplete({'user': user});
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Welcome back, ${user.fullName}! 👋"), backgroundColor: Colors.green));
        }
      } else {
        // Create account logic
        final authData = {
          'role': widget.role == 'freelancer' ? 'Freelancer' : 'Client',
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
        };
        widget.onComplete(authData);
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Account created! Please check your email for the verification link."), 
            backgroundColor: Color(0xFF002F34),
            duration: Duration(seconds: 10),
          )
        );
      }
    } catch (e) {
      String errorMsg = e.toString();
      if (errorMsg.contains("Email not verified")) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMsg), 
            backgroundColor: Colors.orange[800],
            action: SnackBarAction(
              label: "RESEND",
              textColor: Colors.white,
              onPressed: () async {
                try {
                  await FirebaseService().resendVerificationEmail();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Verification email sent!"), backgroundColor: Colors.green));
                } catch (err) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error resending: $err"), backgroundColor: Colors.red));
                }
              },
            ),
          )
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
      }
    } finally {
      setState(() => _isLoading = false);
    }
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
            Text("How would you like to join?", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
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
                        onComplete: widget.onComplete,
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
                        onComplete: widget.onComplete,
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
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(widget.isLogin ? "Log In" : "Create Account", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(icon: Icon(Icons.arrow_back, color: Color(0xFF002F34)), onPressed: () => Navigator.pop(context)),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.isLogin ? "Welcome Back!" : "Create Account", style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
              SizedBox(height: 8),
              Text(widget.isLogin ? "Log in to your existing account" : "Enter your email and password to get started", style: TextStyle(fontSize: 16, color: Colors.grey[600])),
              SizedBox(height: 40),
              _buildLabel("Email *"),
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: _buildInputDecoration("Enter your email"),
                validator: (value) {
                  if (value!.isEmpty) return "Email is required";
                  if (!value.contains('@')) return "Invalid email format";
                  return null;
                },
              ),
              SizedBox(height: 20),
              _buildLabel("Password *"),
              TextFormField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: _buildInputDecoration("Enter your password").copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                validator: (value) {
                  if (value!.isEmpty) return "Password is required";
                  if (value.length < 6) return "Min 6 characters";
                  return null;
                },
              ),
              SizedBox(height: 40),
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _submit,
                  child: _isLoading ? CircularProgressIndicator(color: Colors.white) : Text(widget.isLogin ? "Log In" : "Continue", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Color(0xFF002F34), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
                ),
              ),
              SizedBox(height: 24),
              Center(
                child: TextButton(
                  onPressed: widget.isLogin 
                    ? _showRoleSelection 
                    : () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => AuthPage(role: widget.role, isLogin: true, onComplete: widget.onComplete))),
                  child: Text(widget.isLogin ? "Don't have an account? Sign up" : "Already have an account? Log in", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text) {
    return Padding(padding: const EdgeInsets.only(bottom: 8.0), child: Text(text, style: TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF002F34))));
  }

  InputDecoration _buildInputDecoration(String hint) {
    return InputDecoration(hintText: hint, filled: true, fillColor: Colors.grey[100], border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none), contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 12));
  }
}
