import 'package:flutter/material.dart';
import '../services/firebase_service.dart';
import '../models/order_model.dart';
import '../models/gig_model.dart';
import '../models/user_model.dart';
import '../models/review_model.dart';

class OrderSubmissionPage extends StatefulWidget {
  final Map<String, dynamic> gigData;
  final UserModel currentUser;

  OrderSubmissionPage({required this.gigData, required this.currentUser});

  @override
  _OrderSubmissionPageState createState() => _OrderSubmissionPageState();
}

class _OrderSubmissionPageState extends State<OrderSubmissionPage> {
  int _currentStep = 0;
  final _requirementsController = TextEditingController();
  final _addressController = TextEditingController();
  bool _isLoading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("Submit Your Order", style: TextStyle(color: Color(0xFF002F34), fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(icon: Icon(Icons.arrow_back, color: Color(0xFF002F34)), onPressed: () => Navigator.pop(context)),
      ),
      body: _isLoading ? Center(child: CircularProgressIndicator(color: Color(0xFF002F34))) : Column(
        children: [
          _buildStepIndicator(),
          Expanded(
            child: _currentStep == 0 ? _buildDetailsStep() : _buildConfirmationStep(),
          ),
          _buildBottomAction(),
        ],
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Container(
      padding: EdgeInsets.all(24),
      child: Row(
        children: [
          _stepIcon(1, "Details", _currentStep >= 0),
          Expanded(child: Container(height: 2, color: _currentStep >= 1 ? Color(0xFF002F34) : Colors.grey[300])),
          _stepIcon(2, "Confirm", _currentStep >= 1),
        ],
      ),
    );
  }

  Widget _stepIcon(int step, String label, bool isActive) {
    return Column(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isActive ? Color(0xFF002F34) : Colors.white,
            border: Border.all(color: isActive ? Color(0xFF002F34) : Colors.grey[300]!),
          ),
          child: Center(child: Text(step.toString(), style: TextStyle(color: isActive ? Colors.white : Colors.grey))),
        ),
        SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 12, color: isActive ? Color(0xFF002F34) : Colors.grey)),
      ],
    );
  }

  Widget _buildDetailsStep() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text("Requirements", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
          SizedBox(height: 8),
          Text("Explain what you need the freelancer to do.", style: TextStyle(color: Colors.grey)),
          SizedBox(height: 16),
          TextField(
            controller: _requirementsController,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: "Enter your requirements here...",
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: Color(0xFF002F34))),
            ),
          ),
          SizedBox(height: 24),
          Text("Service Location", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Color(0xFF002F34))),
          SizedBox(height: 16),
          TextField(
            controller: _addressController,
            decoration: InputDecoration(
              hintText: "Enter complete address",
              prefixIcon: Icon(Icons.location_on, color: Color(0xFF002F34)),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfirmationStep() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Column(
              children: [
                _summaryRow("Service", widget.gigData['service'] ?? 'Professional Service'),
                Divider(),
                _summaryRow("Freelancer", widget.gigData['name'] ?? 'Freelancer'),
                Divider(),
                _summaryRow("Total Price", "RS ${widget.gigData['price']}", isBold: true),
              ],
            ),
          ),
          SizedBox(height: 24),
          Text("Review Requirements:", style: TextStyle(fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text(_requirementsController.text, style: TextStyle(color: Colors.grey[700])),
          SizedBox(height: 16),
          Text("Location:", style: TextStyle(fontWeight: FontWeight.bold)),
          SizedBox(height: 8),
          Text(_addressController.text, style: TextStyle(color: Colors.grey[700])),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool isBold = false}) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600])),
          Text(value, style: TextStyle(fontWeight: isBold ? FontWeight.bold : FontWeight.normal, color: Color(0xFF002F34))),
        ],
      ),
    );
  }

  Widget _buildBottomAction() {
    return Container(
      padding: EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -5))],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 50,
        child: ElevatedButton(
          onPressed: () {
            if (_currentStep == 0) {
              if (_requirementsController.text.isEmpty || _addressController.text.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Please fill all fields")));
                return;
              }
              setState(() => _currentStep = 1);
            } else {
              _submitOrder();
            }
          },
          child: Text(_currentStep == 0 ? "Next" : "Confirm & Submit"),
          style: ElevatedButton.styleFrom(
            backgroundColor: Color(0xFF002F34),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
      ),
    );
  }

  void _submitOrder() async {
    setState(() => _isLoading = true);
    try {
      final orderId = "ORD_${DateTime.now().millisecondsSinceEpoch}";
      final order = OrderModel(
        id: orderId,
        gigId: widget.gigData['id'] ?? '',
        gigTitle: widget.gigData['service'],
        gigImage: widget.gigData['image'],
        clientId: widget.currentUser.uid,
        clientName: widget.currentUser.fullName,
        clientImage: widget.currentUser.profileImage ?? '',
        freelancerId: widget.gigData['freelancerId'] ?? 'sample_freelancer', // Should come from gig data
        freelancerName: widget.gigData['name'],
        freelancerImage: widget.gigData['image'],
        packageType: 'basic',
        price: double.parse(widget.gigData['price'].toString()),
        status: 'pending',
        requirements: _requirementsController.text,
        createdAt: DateTime.now(),
        deliveryDate: DateTime.now().add(Duration(days: 2)),
        maxRevisions: 3,
      );

      await FirebaseService().createOrder(order);
      Navigator.pop(context); // Close submission page
      // Maybe show a success dialog or go to My Orders
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Order submitted successfully!"), backgroundColor: Colors.green));
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error submitting order: $e"), backgroundColor: Colors.red));
    } finally {
      setState(() => _isLoading = false);
    }
  }
}

// Payment Screen
class PaymentScreen extends StatefulWidget {
  final OrderModel order;
  PaymentScreen({required this.order});

  @override
  _PaymentScreenState createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  String _selectedMethod = "easypaisa";
  final _phoneController = TextEditingController();
  bool _isLoading = false;

  String? _generatedOtp;

  void _showOtpDialog() {
    _generatedOtp = (1000 + (DateTime.now().millisecondsSinceEpoch % 9000)).toString();
    
    // Simulate SMS notification
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text("SMS: Your ServiceConnect OTP is $_generatedOtp"),
        duration: Duration(seconds: 10),
        backgroundColor: Color(0xFF002F34),
        action: SnackBarAction(label: "COPY", textColor: Colors.white, onPressed: () {}),
      ),
    );

    final otpController = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text("Verify OTP", style: TextStyle(fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text("A 4-digit code has been sent to your number. Check your notifications."),
            SizedBox(height: 16),
            TextField(
              controller: otpController,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: InputDecoration(hintText: "Enter OTP"),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text("Cancel")),
          ElevatedButton(
            onPressed: () async {
              if (otpController.text == _generatedOtp) {
                Navigator.pop(context);
                _processPayment();
              } else {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Invalid OTP")));
              }
            },
            child: Text("Verify"),
          ),
        ],
      ),
    );
  }

  void _processPayment() async {
    setState(() => _isLoading = true);
    try {
      // Simulate deduction
      double total = widget.order.price;
      double commission = total * 0.10;
      double freelancerShare = total - commission;

      await FirebaseService().updateOrderStatus(widget.order.id, 'paid');
      
      // Show Success Dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          title: Icon(Icons.check_circle, color: Colors.green, size: 60),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Payment Successful!", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              SizedBox(height: 16),
              Text("Total Amount: RS $total"),
              Text("Admin Commission (10%): RS $commission"),
              Text("Sent to Freelancer: RS $freelancerShare"),
            ],
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // Close success dialog
                Navigator.pop(context); // Close payment screen
                _showReviewDialog();
              },
              child: Text("Continue to Review"),
            ),
          ],
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Payment failed: $e")));
    } finally {
      setState(() => _isLoading = false);
    }
  }

  void _showReviewDialog() {
    // We'll call this from the parent page or handle it here
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Payment Selection")),
      body: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          children: [
            _methodTile("easypaisa", "EasyPaisa", "assets/images/easypaisa.png"),
            SizedBox(height: 12),
            _methodTile("jazzcash", "JazzCash", "assets/images/jazzcash.png"),
            SizedBox(height: 24),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: "Account Number",
                hintText: "03XXXXXXXXX",
                border: OutlineInputBorder(),
              ),
            ),
            Spacer(),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                onPressed: () {
                  if (_phoneController.text.length < 10) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Enter valid phone number")));
                    return;
                  }
                  _showOtpDialog();
                },
                child: Text("Pay RS ${widget.order.price}"),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _methodTile(String value, String label, String img) {
    bool isSelected = _selectedMethod == value;
    return InkWell(
      onTap: () => setState(() => _selectedMethod = value),
      child: Container(
        padding: EdgeInsets.all(16),
        decoration: BoxDecoration(
          border: Border.all(color: isSelected ? Color(0xFF002F34) : Colors.grey[300]!, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_off, color: Color(0xFF002F34)),
            SizedBox(width: 12),
            Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
