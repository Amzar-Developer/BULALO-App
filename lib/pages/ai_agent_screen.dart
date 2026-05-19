import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/speech_service.dart';
import '../services/firebase_service.dart';
import '../services/ai_agent_orchestrator.dart';
import '../models/models.dart';

class AIAgentScreen extends StatefulWidget {
  final UserModel? currentUser;
  final String activeLocation;

  AIAgentScreen({required this.currentUser, required this.activeLocation});

  @override
  _AIAgentScreenState createState() => _AIAgentScreenState();
}

class _AIAgentScreenState extends State<AIAgentScreen> with TickerProviderStateMixin {
  // Brand color scheme constants (Signature OLX Premium Teal & Mint)
  static const Color brandBackground = Color(0xFF002529); // Premium deepest dark teal
  static const Color brandAppBar = Color(0xFF033F46); // Rich brand teal
  static const Color brandAccent = Color(0xFF00E676); // Mint green accent
  static const Color brandAccentSecondary = Color(0xFF10B981); // Soothing green
  static const Color brandUserBubble = Color(0xFF002F34); // OLX Signature Teal
  static const Color brandAIBubble = Color(0xFF0A4E56); // Rich Ocean Teal
  static const Color brandCardColor = Color(0xFF02363D); // Premium dark card teal

  final AIAgentOrchestrator _orchestrator = AIAgentOrchestrator();
  final FirebaseService _firebaseService = FirebaseService();
  final ImagePicker _imagePicker = ImagePicker();

  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<Map<String, dynamic>> _pastConversations = [];
  String? _currentConvoId;

  // Chat message model representation
  final List<Map<String, dynamic>> _messages = [];
  final List<String> _traceLogs = [];
  
  bool _isWaitingForAI = false;
  String _activeAIStatus = "";
  bool _showTerminalLogs = false;

  // Voice mode state variables
  bool _isVoiceModeActive = false;
  bool _isMicRecording = false;
  String _voiceStatusText = "Tap mic to start speaking...";
  List<double> _soundwaves = List.filled(15, 10.0);
  Timer? _waveTimer;


  // Gig creation media
  List<String> _pickedGigImages = [];

  String get _storageKey => 'past_conversations_${widget.currentUser?.uid ?? "guest"}';

  Future<void> _loadPastConversations() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString(_storageKey);
    if (data != null) {
      setState(() {
        _pastConversations = List<Map<String, dynamic>>.from(json.decode(data));
      });
    } else {
      setState(() {
        _pastConversations = [];
      });
    }
  }

  Future<void> _saveCurrentConversation() async {
    if (_messages.length <= 1) return; // Greeting only, don't save
    final prefs = await SharedPreferences.getInstance();
    
    // Find first user message for title
    String title = "Conversation";
    for (var msg in _messages) {
      if (msg["sender"] == "user") {
        title = msg["text"];
        if (title.length > 28) {
          title = title.substring(0, 25) + "...";
        }
        break;
      }
    }

    String convoId = _currentConvoId ?? DateTime.now().millisecondsSinceEpoch.toString();
    _currentConvoId = convoId;

    Map<String, dynamic> convo = {
      "id": convoId,
      "title": title,
      "timestamp": DateTime.now().toIso8601String(),
      "messages": _messages,
    };

    int existingIdx = _pastConversations.indexWhere((c) => c["id"] == convoId);
    if (existingIdx != -1) {
      _pastConversations[existingIdx] = convo;
    } else {
      _pastConversations.insert(0, convo);
    }

    await prefs.setString(_storageKey, json.encode(_pastConversations));
    setState(() {});
  }

  void _startNewChat() {
    _saveCurrentConversation(); // Save active one first
    setState(() {
      _currentConvoId = null;
      _messages.clear();
      _messages.add({
        "sender": "ai",
        "text": "HI, Me Bulalo ka AI Agent hon. Me aap kaliye services book kr sakta hon or aapkeliye gigs bhi bna sakta hon. Me aapki kaise madad karon?",
        "type": "text",
      });
      // Reset orchestrator states
      _orchestrator.isCreatingGig = false;
      _orchestrator.gigCreationStep = 0;
      _orchestrator.tempGigData.clear();
    });
    _traceLogs.add("🎨 Started a fresh new chat session.");
  }

  void _loadConversation(Map<String, dynamic> convo) {
    setState(() {
      _currentConvoId = convo["id"];
      _messages.clear();
      _messages.addAll(List<Map<String, dynamic>>.from(convo["messages"]));
      // Reset orchestrator states to prevent stuck logic
      _orchestrator.isCreatingGig = false;
      _orchestrator.gigCreationStep = 0;
      _orchestrator.tempGigData.clear();
    });
    _traceLogs.add("📁 Loaded conversation session: \"${convo["title"]}\"");
  }

  @override
  void initState() {
    super.initState();
    _orchestrator.init(); // Load Gemini API Key
    _loadPastConversations();
    
    // Initialize Web Speech Recognition
    if (kIsWeb) {
      try {
        if (SpeechService.instance.isSupported) {
          SpeechService.instance.init(
            onResult: (transcript) {
              _stopMicRecordingAndProcess(
                simulatedQuery: transcript,
                spokenSpeech: transcript,
              );
            },
            onError: (error) {
              debugPrint("Speech recognition error event: $error");
            },
          );
        }
      } catch (e) {
        debugPrint("Speech recognition initialization failed: $e");
      }
    }
    
    // Add welcome message
    _messages.add({
      "sender": "ai",
      "text": "HI, Me Bulalo ka AI Agent hon. Me aap kaliye services book kr sakta hon or aapkeliye gigs bhi bna sakta hon. Me aapki kaise madad karon?",
      "type": "text",
    });

    _traceLogs.add("⚙️ [System State] Bulalo AI Agent initialized successfully.");
    _traceLogs.add("🔗 [Orchestration Core] Powered by Google Antigravity AI Engine.");
  }

  @override
  void dispose() {
    _waveTimer?.cancel();
    super.dispose();
  }

  /// Sends the text query to the Orchestrator
  Future<void> _handleSendMessage({String? customText, bool isVoiceCommand = false}) async {
    String text = customText ?? _textController.text.trim();
    if (text.isEmpty) return;

    if (customText == null) _textController.clear();

    setState(() {
      _messages.add({
        "sender": "user",
        "text": text,
        "type": "text",
      });
      _isWaitingForAI = true;
      _activeAIStatus = "Analyzing query...";
    });

    _scrollToBottom();

    // Call orchestrator
    await _orchestrator.processQuery(
      query: text,
      currentUser: widget.currentUser,
      activeLocation: widget.activeLocation,
      onUpdate: (status, speakText, responseData, logs) {
        if (mounted) {
          setState(() {
            _activeAIStatus = status;
            _traceLogs.clear();
            _traceLogs.addAll(logs);
          });
          
          if (status.contains("Confirmed") || 
              status.contains("Published") || 
              status.contains("Sent Successfully") || 
              status.contains("Awaiting") ||
              status.contains("Required") ||
              status.contains("Ready") ||
              status.contains("Error") ||
              status.contains("Found")) {
            
            // AI finished sub-task! Speak output ONLY if voice mode triggered it
            if (isVoiceCommand) {
              String spokenText = (responseData != null && responseData is Map && responseData.containsKey("speakUrdu"))
                  ? responseData["speakUrdu"]
                  : speakText;
              _speakDynamicResponse(spokenText);
            }

            setState(() {
              _isWaitingForAI = false;
              _messages.add({
                "sender": "ai",
                "text": speakText,
                "type": responseData != null ? responseData["type"] : "text",
                "data": responseData,
              });
            });
            _scrollToBottom();
            _saveCurrentConversation();
          }
        }
      },
    );
  }

  /// Direct browser voice synthesis - Urdu/English support with zero dependencies
  void _speakDynamicResponse(String text) {
    if (!kIsWeb) return; // Works natively on web (Edge/Chrome build)
    SpeechService.instance.speak(text);
  }

  /// Opens Antigravity trace logs as a beautiful bottom sheet overlay
  void _openTerminalBottomSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: BoxDecoration(
            color: Color(0xFF030712),
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
            border: Border(top: BorderSide(color: Color(0xFF10B981), width: 1.5)),
          ),
          child: Column(
            children: [
              // Handle bar
              Container(
                margin: EdgeInsets.only(top: 12, bottom: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey[700],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(color: Color(0xFF10B981), shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Color(0xFF10B981), blurRadius: 6)],
                      ),
                    ),
                    SizedBox(width: 10),
                    Text(
                      "ANTIGRAVITY TRACE CONSOLE",
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF10B981),
                        letterSpacing: 1.2,
                      ),
                    ),
                    Spacer(),
                    Text(
                      "${_traceLogs.length} events",
                      style: TextStyle(color: Colors.grey[600], fontSize: 11),
                    ),
                  ],
                ),
              ),
              Divider(color: Colors.grey[900], height: 1),
              // Logs list
              Expanded(
                child: _traceLogs.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.terminal, color: Colors.grey[700], size: 40),
                            SizedBox(height: 12),
                            Text(
                              "No agent activity yet.\nSend a message to start the pipeline.",
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey[600], fontSize: 12),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.all(16),
                        itemCount: _traceLogs.length,
                        itemBuilder: (context, index) {
                          final log = _traceLogs[index];
                          Color logColor = Colors.grey[400]!;
                          if (log.contains("✅")) logColor = Color(0xFF10B981);
                          if (log.contains("🧠")) logColor = brandAccent;
                          if (log.contains("📍")) logColor = Color(0xFF3B82F6);
                          if (log.contains("⚡")) logColor = Color(0xFFF59E0B);
                          if (log.contains("🔍")) logColor = Color(0xFF06B6D4);
                          if (log.contains("⚠️")) logColor = Colors.redAccent;
                          if (log.contains("🎯")) logColor = Color(0xFF10B981);

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 5.0),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "${index + 1}".padLeft(2, '0'),
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 10,
                                    color: Colors.grey[700],
                                  ),
                                ),
                                SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    log,
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      fontSize: 11,
                                      color: logColor,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _scrollToBottom() {
    Timer(Duration(milliseconds: 300), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Triggers standard image picking inside Gig Creator card
  Future<void> _pickGigImagesFromGallery() async {
    try {
      final List<XFile>? pickedFiles = await _imagePicker.pickMultiImage(
        imageQuality: 70,
        maxWidth: 800,
      );

      if (pickedFiles != null && pickedFiles.isNotEmpty) {
        setState(() {
          _pickedGigImages = pickedFiles.map((file) => file.path).toList();
        });
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("${_pickedGigImages.length} images selected successfully! 📷"), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error picking images: $e"), backgroundColor: Colors.red),
      );
    }
  }

  /// Triggers the Gig publisher call to Orchestrator
  Future<void> _publishAIGigNow() async {
    if (widget.currentUser == null) return;

    setState(() {
      _isWaitingForAI = true;
      _activeAIStatus = "Uploading media & publishing gig...";
    });

    await _orchestrator.publishAIGig(
      currentUser: widget.currentUser!,
      pickedImages: _pickedGigImages,
      onUpdate: (status, speakText, responseData, logs) {
        if (mounted) {
          setState(() {
            _activeAIStatus = status;
            _traceLogs.clear();
            _traceLogs.addAll(logs);
          });

          if (status.contains("Successfully") || status.contains("Error")) {
            _speakDynamicResponse(speakText);
            setState(() {
              _isWaitingForAI = false;
              _messages.add({
                "sender": "ai",
                "text": speakText,
                "type": responseData != null ? responseData["type"] : "text",
                "data": responseData,
              });
              _pickedGigImages.clear();
            });
            _scrollToBottom();
            _saveCurrentConversation();
          }
        }
      },
    );
  }

  /// Activates full screen voice backdrop visualizer
  void _toggleVoiceMode() {
    setState(() {
      _isVoiceModeActive = !_isVoiceModeActive;
      _isMicRecording = false;
      _voiceStatusText = _isVoiceModeActive ? "Hold Microphone to speak..." : "Tap mic to start speaking...";
    });

    if (!_isVoiceModeActive) {
      _waveTimer?.cancel();
    }
  }

  /// Simulates and records mic speech recording visualizer ripples
  void _startMicRecording() {
    setState(() {
      _isMicRecording = true;
      _voiceStatusText = "Suniye, Main Sun Raha Hoon...\n(Listening...)";
    });

    if (kIsWeb && SpeechService.instance.isSupported) {
      try {
        SpeechService.instance.start();
      } catch (e) {
        debugPrint("Error starting speech recognition: $e");
      }
    }

    _waveTimer = Timer.periodic(Duration(milliseconds: 100), (timer) {
      if (mounted && _isMicRecording) {
        setState(() {
          _soundwaves = List.generate(15, (index) => 10.0 + Random().nextDouble() * 50.0);
        });
      }
    });
  }

  void _stopMicRecordingAndProcess({required String simulatedQuery, required String spokenSpeech}) {
    _waveTimer?.cancel();
    setState(() {
      _isMicRecording = false;
      _voiceStatusText = "Processing spoken audio...";
    });

    if (kIsWeb && SpeechService.instance.isSupported) {
      try {
        SpeechService.instance.stop();
      } catch (e) {
        debugPrint("Error stopping speech recognition: $e");
      }
    }

    // Route to chatbot query
    Timer(Duration(milliseconds: 500), () {
      setState(() {
        _isVoiceModeActive = false;
      });
      _handleSendMessage(customText: simulatedQuery, isVoiceCommand: true);
    });
  }

  @override
  void _showApiKeyDialog() {
    TextEditingController keyController = TextEditingController(text: AIAgentOrchestrator.geminiApiKey == 'YOUR_GEMINI_API_KEY_HERE' ? '' : AIAgentOrchestrator.geminiApiKey);
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: Color(0xFF1E293B),
          title: Text("Gemini Configuration", style: TextStyle(color: Colors.white)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text("Enter your Gemini API Key to enable the intelligent brain for the Bulalo Agent.", style: TextStyle(color: Colors.grey[400], fontSize: 12)),
              SizedBox(height: 16),
              TextField(
                controller: keyController,
                style: TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: "AIzaSy...",
                  hintStyle: TextStyle(color: Colors.grey[600]),
                  filled: true,
                  fillColor: Color(0xFF0F172A),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text("Cancel", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                if (keyController.text.trim().isNotEmpty) {
                  _orchestrator.updateApiKey(keyController.text.trim());
                  _traceLogs.add("🔑 [System] Gemini API Key updated.");
                  setState(() {});
                }
                Navigator.pop(context);
              },
              style: ElevatedButton.styleFrom(backgroundColor: brandAccentSecondary),
              child: Text("Save", style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  void _showModelSwitcher() {
    final List<Map<String, String>> availableModels = [
      {"id": "gemini-2.5-flash", "name": "Gemini 2.5 Flash (Ultra Fast & Free)"},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Color(0xFF1E293B),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Container(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Select AI Model", style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                SizedBox(height: 10),
                ...availableModels.map((model) {
                  bool isActive = AIAgentOrchestrator.activeModel == model["id"];
                  return ListTile(
                    leading: Icon(Icons.psychology, color: isActive ? brandAccent : Colors.grey),
                    title: Text(model["name"]!, style: TextStyle(color: isActive ? Colors.white : Colors.grey[400])),
                    trailing: isActive ? Icon(Icons.check_circle, color: Color(0xFF10B981)) : null,
                    onTap: () {
                      setState(() {
                        AIAgentOrchestrator.activeModel = model["id"]!;
                      });
                      Navigator.pop(context);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Switched to ${model["name"]}'), duration: Duration(seconds: 2), backgroundColor: brandAccentSecondary),
                      );
                    },
                  );
                }).toList(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildConversationsDrawer(BuildContext context) {
    return Drawer(
      child: Container(
        color: brandBackground,
        child: Column(
          children: [
            // Drawer Header
            Container(
              padding: EdgeInsets.only(top: 50, bottom: 20, left: 16, right: 16),
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [brandAppBar, brandUserBubble],
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.history, color: Colors.white),
                  SizedBox(width: 10),
                  Text(
                    "CONVERSATION HISTORY",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                ],
              ),
            ),
            
            // New Chat Button
            Padding(
              padding: EdgeInsets.all(16),
              child: ElevatedButton.icon(
                icon: Icon(Icons.add, size: 18),
                label: Text("NEW CHAT", style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.0)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: brandAccentSecondary,
                  foregroundColor: Colors.white,
                  minimumSize: Size(double.infinity, 45),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () {
                  _startNewChat();
                  Navigator.of(context).pop(); // Close drawer
                },
              ),
            ),

            Divider(color: Colors.teal[900], height: 1),

            // History List
            Expanded(
              child: _pastConversations.isEmpty
                  ? Center(
                      child: Text(
                        "No past chats yet.\nStart typing to create one!",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
                      ),
                    )
                  : ListView.builder(
                      itemCount: _pastConversations.length,
                      itemBuilder: (context, idx) {
                        final convo = _pastConversations[idx];
                        bool isActive = convo["id"] == _currentConvoId;
                        return Container(
                          margin: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            color: isActive ? brandCardColor : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: ListTile(
                            leading: Icon(
                              Icons.chat_bubble_outline,
                              color: isActive ? brandAccent : Colors.grey[400],
                              size: 18,
                            ),
                            title: Text(
                              convo["title"] ?? "Conversation",
                              style: TextStyle(
                                color: isActive ? brandAccent : Colors.white,
                                fontSize: 12,
                                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              convo["timestamp"] != null
                                  ? convo["timestamp"].toString().substring(0, 10)
                                  : "",
                              style: TextStyle(color: Colors.grey[500], fontSize: 10),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.delete_outline, color: Colors.red[400], size: 16),
                              onPressed: () async {
                                final prefs = await SharedPreferences.getInstance();
                                setState(() {
                                  _pastConversations.removeAt(idx);
                                  if (_currentConvoId == convo["id"]) {
                                    _currentConvoId = null;
                                  }
                                });
                                await prefs.setString(_storageKey, json.encode(_pastConversations));
                                _traceLogs.add("🗑️ Deleted past conversation.");
                              },
                            ),
                            onTap: () {
                              _loadConversation(convo);
                              Navigator.of(context).pop(); // Close drawer
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: brandBackground, // Premium Dark Space theme
      endDrawer: _buildConversationsDrawer(context),
      appBar: AppBar(
        backgroundColor: brandAppBar,
        elevation: 4,
        iconTheme: IconThemeData(color: Colors.white),
        title: Row(
          children: [
            Stack(
              children: [
                CircleAvatar(
                  backgroundColor: brandAccent,
                  child: Icon(Icons.rocket_launch, color: brandAppBar),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Colors.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: [BoxShadow(color: Colors.green, blurRadius: 4)],
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(width: 12),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Bulalo AI Agent", style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white), overflow: TextOverflow.ellipsis),
                  Text("Orchestrated by Google Antigravity", style: TextStyle(fontSize: 10, color: Colors.grey[400]), overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.vpn_key, color: Colors.amber),
            onPressed: _showApiKeyDialog,
            tooltip: "Configure Gemini API Key",
          ),
          IconButton(
            icon: Icon(Icons.terminal, color: Color(0xFF10B981)),
            onPressed: _openTerminalBottomSheet,
            tooltip: "View Antigravity Trace Logs",
          ),
          IconButton(
            icon: Icon(Icons.menu, color: Colors.white),
            onPressed: () {
              _scaffoldKey.currentState?.openEndDrawer();
            },
            tooltip: "Past Conversations & Actions",
          ),
        ],
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // Full-width Chat Feed
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Color(0xFF0F172A),
                  ),
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.all(16),
                    itemCount: _messages.length + (_isWaitingForAI ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return _buildWorkingStatusBubble();
                      }
                      return _buildMessageBubble(_messages[index]);
                    },
                  ),
                ),
              ),

              // Chat text input panel
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: brandAppBar,
                child: SafeArea(
                  child: Row(
                    children: [
                      IconButton(
                        icon: Icon(Icons.add_circle_outline, color: brandAccent),
                        onPressed: _showModelSwitcher,
                        padding: EdgeInsets.zero,
                        constraints: BoxConstraints(),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            color: brandBackground,
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: brandAppBar.withOpacity(0.5)),
                          ),
                          child: Row(
                            children: [
                              SizedBox(width: 16),
                              Expanded(
                                child: TextField(
                                  controller: _textController,
                                  style: TextStyle(color: Colors.white),
                                  decoration: InputDecoration(
                                    hintText: "Type e.g., Plumber near G-13...",
                                    hintStyle: TextStyle(color: Colors.grey[500]),
                                    border: InputBorder.none,
                                  ),
                                  onSubmitted: (_) => _handleSendMessage(),
                                ),
                              ),
                              IconButton(
                                icon: Icon(Icons.send, color: brandAccent),
                                onPressed: () => _handleSendMessage(),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      GestureDetector(
                        onTap: _toggleVoiceMode,
                        child: Container(
                          padding: EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [brandAccent, brandAccentSecondary]),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(color: brandAccent.withOpacity(0.4), blurRadius: 8, spreadRadius: 2)
                            ],
                          ),
                          child: Icon(Icons.mic, color: brandAppBar),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // VOICE MODE PULSING BACKDROP BLUR OVERLAY
          if (_isVoiceModeActive) _buildVoiceModeOverlay(),
        ],
      ),
    );
  }

  /// Builds a typing/waiting indicator bubble with active sub-task status
  Widget _buildWorkingStatusBubble() {
    return Align(
      alignment: Alignment.centerLeft,
      key: ValueKey("ai_working"),
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 8),
        padding: EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: brandAIBubble,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: brandAccent.withOpacity(0.3)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                valueColor: AlwaysStoppedAnimation<Color>(brandAccent),
              ),
            ),
            SizedBox(width: 12),
            Text(
              _activeAIStatus,
              style: TextStyle(color: Colors.grey[200], fontSize: 13, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
            ),
          ],
        ),
      ),
    );
  }

  /// Main message bubble dispatcher
  Widget _buildMessageBubble(Map<String, dynamic> msg) {
    bool isUser = msg["sender"] == "user";
    
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.symmetric(vertical: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
        child: Column(
          crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            // Chat Bubble Text
            Container(
              padding: EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isUser ? brandUserBubble : brandAIBubble,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: isUser ? Radius.circular(16) : Radius.zero,
                  bottomRight: isUser ? Radius.zero : Radius.circular(16),
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2))
                ],
              ),
              child: Text(
                msg["text"],
                style: TextStyle(color: Colors.white, fontSize: 14, height: 1.4),
              ),
            ),
            
            // Action Buttons under AI response
            if (!isUser && msg["type"] == "text")
              Padding(
                padding: const EdgeInsets.only(top: 4.0, left: 4.0),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildActionIconBtn(Icons.thumb_up_alt_outlined),
                    SizedBox(width: 8),
                    _buildActionIconBtn(Icons.thumb_down_alt_outlined),
                    SizedBox(width: 8),
                    _buildActionIconBtn(Icons.copy, onTap: () {
                      Clipboard.setData(ClipboardData(text: msg["text"]));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copied to clipboard'), duration: Duration(seconds: 1), backgroundColor: Color(0xFF1E293B)),
                      );
                    }),
                    SizedBox(width: 8),
                    _buildActionIconBtn(Icons.more_vert),
                  ],
                ),
              ),

            // If AI response contains rich visual objects (Receipt, Gig creator, etc.)
            if (!isUser && msg["type"] == "receipt") 
              _buildDigitalReceiptCard(msg["data"]),
            if (!isUser && msg["type"] == "gig_draft")
              _buildGigDraftCard(msg["data"]),
          ],
        ),
      ),
    );
  }

  Widget _buildActionIconBtn(IconData icon, {VoidCallback? onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Icon(icon, size: 16, color: Colors.grey[500]),
    );
  }

  /// 1. Premium Booking Receipt Card (Perforated Slip styling)
  Widget _buildDigitalReceiptCard(dynamic data) {
    final provider = data["provider"];
    final order = data["order"];
    final location = data["resolvedLocation"];

    return Container(
      margin: EdgeInsets.only(top: 12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Slip
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [Color(0xFF0F172A), Color(0xFF1E293B)]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("BOOKING CONFIRMED", style: TextStyle(color: Color(0xFF10B981), fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.2)),
                    SizedBox(height: 4),
                    Text(provider["service"].toString().toUpperCase(), style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                  ],
                ),
                Icon(Icons.check_circle, color: Color(0xFF10B981), size: 36),
              ],
            ),
          ),

          // Provider Section
          Padding(
            padding: EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundImage: NetworkImage(provider["image"]),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(provider["name"], style: TextStyle(color: Color(0xFF0F172A), fontWeight: FontWeight.bold, fontSize: 15)),
                      SizedBox(height: 2),
                      Row(
                        children: [
                          Icon(Icons.star, color: Colors.amber, size: 14),
                          SizedBox(width: 4),
                          Flexible(
                            child: Text("${provider["rating"]} Rating", style: TextStyle(color: Colors.grey[700], fontSize: 12), overflow: TextOverflow.ellipsis),
                          ),
                          SizedBox(width: 6),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                            decoration: BoxDecoration(color: Colors.green[50], borderRadius: BorderRadius.circular(4)),
                            child: Text(provider["verified"] ? "✓ Verified" : "Active", style: TextStyle(color: Colors.green[800], fontSize: 9, fontWeight: FontWeight.bold)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text("${provider["distance"]} km", style: TextStyle(color: brandAccentSecondary, fontWeight: FontWeight.bold, fontSize: 14)),
                    Text("Away", style: TextStyle(color: Colors.grey[500], fontSize: 10)),
                  ],
                ),
              ],
            ),
          ),

          // Perforated separator look
          Row(
            children: List.generate(
              30,
              (index) => Expanded(
                child: Container(
                  margin: EdgeInsets.symmetric(horizontal: 2),
                  height: 1,
                  color: Colors.grey[300],
                ),
              ),
            ),
          ),

          // Details Section
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              children: [
                _buildReceiptRow("Ticket ID", "#${order["id"]}", isBoldValue: true),
                _buildReceiptRow("Location", location),
                _buildReceiptRow("Schedule Slot", "Tomorrow (10:00 AM)"),
                _buildReceiptRow("Reminder System", "Scheduled 1 hr before", valueColor: brandAccentSecondary),
                Divider(color: Colors.grey[200]),
                _buildReceiptRow("Total Cost Estimate", "Rs. ${order["price"].toStringAsFixed(0)}", isPrice: true),
              ],
            ),
          ),

          // Barcode / QR Code graphical look
          Container(
            padding: EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.qr_code_2, color: Color(0xFF0F172A), size: 40),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("AUTOMATED STATE SYNC", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                      Text("Registered real pending order in database.", style: TextStyle(fontSize: 9, color: Colors.grey[500])),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReceiptRow(String label, String value, {bool isBoldValue = false, bool isPrice = false, Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 13)),
          Text(
            value,
            style: TextStyle(
              color: isPrice ? Color(0xFF10B981) : (valueColor ?? Color(0xFF0F172A)),
              fontWeight: (isBoldValue || isPrice) ? FontWeight.bold : FontWeight.normal,
              fontSize: isPrice ? 16 : 13,
            ),
          ),
        ],
      ),
    );
  }

  /// 2. Interactive Gig Creator Card
  Widget _buildGigDraftCard(dynamic data) {
    int step = data["step"] ?? 1;
    String category = data["category"] ?? "Service";
    String? subcategory = data["subcategory"];
    String title = data["title"] ?? "";
    String description = data["description"] ?? "";
    List<dynamic>? subcategories = data["subcategories"];

    return Container(
      margin: EdgeInsets.only(top: 12),
      width: double.infinity,
      decoration: BoxDecoration(
        color: brandCardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: brandAccent, width: 1.5),
        boxShadow: [
          BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 4))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Banner
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [brandAppBar, brandUserBubble]),
              borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Icon(Icons.handyman, color: Colors.white, size: 20),
                SizedBox(width: 8),
                Text("AI GIG CREATOR ENGINE", style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
              ],
            ),
          ),

          // Fields
          Padding(
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("Category", style: TextStyle(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.bold)),
                Text(category, style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                SizedBox(height: 12),
                
                if (subcategory != null) ...[
                  Text("Sub-Category", style: TextStyle(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.bold)),
                  Text(subcategory, style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold)),
                  SizedBox(height: 12),
                ],

                Text("Auto-Generated Title", style: TextStyle(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.bold)),
                Text(title, style: TextStyle(color: Colors.white, fontSize: 13)),
                SizedBox(height: 12),

                Text("Auto-Generated Description", style: TextStyle(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.bold)),
                Text(description, style: TextStyle(color: Colors.grey[300], fontSize: 12, height: 1.3)),
                SizedBox(height: 16),

                // Interactive step indicators
                if (step == 1) ...[
                  Divider(color: Colors.grey[800]),
                  Row(
                    children: [
                      Icon(Icons.help_outline, color: Colors.amber, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Bhai, sub-category reply me type karein ya niche diye gaye option par click karein:",
                          style: TextStyle(color: Colors.amber, fontSize: 11, fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  if (subcategories != null)
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: subcategories.map((sub) {
                        return ActionChip(
                          backgroundColor: Color(0xFF334155),
                          label: Text(sub.toString(), style: TextStyle(color: Colors.white, fontSize: 11)),
                          onPressed: () {
                            _textController.text = sub.toString();
                            _handleSendMessage();
                          },
                        );
                      }).toList(),
                    ),
                ],

                if (step == 2) ...[
                  Divider(color: Colors.grey[800]),
                  Row(
                    children: [
                      Icon(Icons.help_outline, color: Colors.amber, size: 18),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Bhai, pricing reply me type karein (E.g. 500) taake main aage barh sakoon.",
                          style: TextStyle(color: Colors.amber, fontSize: 11, fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                ],

                if (step == 3) ...[
                  Divider(color: Colors.grey[800]),
                  Text("Gig Gallery Images", style: TextStyle(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  
                  // Selected Images gallery preview
                  if (_pickedGigImages.isNotEmpty)
                    Container(
                      height: 50,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: _pickedGigImages.length,
                        itemBuilder: (context, idx) => Container(
                          margin: EdgeInsets.only(right: 8),
                          width: 50,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white24),
                            image: DecorationImage(
                              image: NetworkImage("https://picsum.photos/100?image=$idx"), // Visual feedback on web
                              fit: BoxFit.cover,
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Text("No custom images uploaded yet. Fallback stock plumber cover will be linked.", style: TextStyle(color: Colors.grey[500], fontSize: 10)),
                  
                  SizedBox(height: 12),
                  
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: Icon(Icons.photo_library, size: 16),
                          label: Text("Pick Images"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFF475569),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: _pickGigImagesFromGallery,
                        ),
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: Icon(Icons.rocket_launch, size: 16),
                          label: Text("Publish Gig"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Color(0xFF10B981),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: _publishAIGigNow,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 3. Beautiful Voice mode backdrop blur overlay with live timer recording and voice synthesis spoken outputs
  Widget _buildVoiceModeOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.85),
      width: double.infinity,
      height: double.infinity,
      child: SafeArea(
        child: SingleChildScrollView(
          child: Container(
            constraints: BoxConstraints(
              minHeight: MediaQuery.of(context).size.height -
                  MediaQuery.of(context).padding.top -
                  MediaQuery.of(context).padding.bottom -
                  40, // subtract header/padding margin
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
            // Header
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                      ),
                      SizedBox(width: 8),
                      Text("LIVE VOICE MODE", style: TextStyle(color: Colors.grey[400], fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.1)),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Icons.close, color: Colors.white, size: 28),
                    onPressed: _toggleVoiceMode,
                  ),
                ],
              ),
            ),

            // Pulsing Voice Ripples Soundwaves Panel
            Column(
              children: [
                Text(
                  _voiceStatusText,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w500),
                ),
                SizedBox(height: 40),
                
                // Soundwaves Visualizer ripples
                Container(
                  height: 100,
                  padding: EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: List.generate(
                      _soundwaves.length,
                      (idx) => Container(
                        margin: EdgeInsets.symmetric(horizontal: 3),
                        width: 6,
                        height: _isMicRecording ? _soundwaves[idx] : 10.0,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [brandAccent, brandAccentSecondary],
                          ),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Quick Voice trigger buttons (Hackathon Life-Saver Demo features)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0),
              child: Column(
                children: [
                  Text(
                    "QUICK VOICE DEMO TRIGGERS",
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey[600], letterSpacing: 1.2),
                  ),
                  SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [
                      _buildQuickVoiceChip("Mujhe Plumber chahiye", "Mujhe kal subah plumber chahiye G-13 me"),
                      _buildQuickVoiceChip("Main Electrician hon, gig bana do", "Main bijli ka kam krta hon plumber gig bana do"),
                      _buildQuickVoiceChip("Ahmed Ali ko message kardo", "Ahmed Ali ko message kardo k main aarha hon"),
                    ],
                  ),
                ],
              ),
            ),

            // Pulsing Mic Record Controller button
            Padding(
              padding: const EdgeInsets.only(bottom: 40.0),
              child: GestureDetector(
                onTapDown: (_) => _startMicRecording(),
                onTapUp: (_) {
                  if (!kIsWeb || !SpeechService.instance.isSupported) {
                    _stopMicRecordingAndProcess(
                      simulatedQuery: "Mujhe kal subah G-13 mein plumber chahiye",
                      spokenSpeech: "Mujhe plumber ki zaroorat hai",
                    );
                  } else {
                    _waveTimer?.cancel();
                    setState(() {
                      _isMicRecording = false;
                      _voiceStatusText = "Processing spoken audio...";
                    });
                    try {
                      SpeechService.instance.stop();
                    } catch (e) {
                      debugPrint("Error stopping speech: $e");
                    }
                  }
                },
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [brandAccent, brandAccentSecondary]),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: brandAccent.withOpacity(0.5),
                        blurRadius: _isMicRecording ? 24 : 12,
                        spreadRadius: _isMicRecording ? 6 : 2,
                      )
                    ],
                  ),
                  child: Icon(
                    _isMicRecording ? Icons.mic : Icons.mic_none,
                    color: brandAppBar,
                    size: 40,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);
}

  Widget _buildQuickVoiceChip(String displayLabel, String queryToSend) {
    return ActionChip(
      backgroundColor: brandAppBar,
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      label: Text(displayLabel, style: TextStyle(color: Colors.white, fontSize: 11)),
      onPressed: () {
        _stopMicRecordingAndProcess(
          simulatedQuery: queryToSend,
          spokenSpeech: displayLabel,
        );
      },
    );
  }
}
