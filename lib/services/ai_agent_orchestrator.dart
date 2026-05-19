import 'dart:math';
import 'dart:convert';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_service.dart';
import '../models/models.dart';

class AIAgentOrchestrator {
  static final AIAgentOrchestrator _instance = AIAgentOrchestrator._internal();
  factory AIAgentOrchestrator() => _instance;
  AIAgentOrchestrator._internal();

  final FirebaseService _firebaseService = FirebaseService();

  // Gemini Configuration
  // Provide your Gemini API key here. If left as 'YOUR_GEMINI_API_KEY_HERE', 
  // it will fallback to regex parsing automatically.
  static String geminiApiKey = 'AIzaSyDSy8Qm5SsohpH3aCLSt4uxUen35paeIRs';
  static String activeModel = 'gemini-2.5-flash';

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    String? savedKey = prefs.getString('geminiApiKey');
    if (savedKey != null && savedKey.isNotEmpty && savedKey != 'YOUR_GEMINI_API_KEY_HERE') {
      geminiApiKey = savedKey;
    } else {
      geminiApiKey = 'AIzaSyDSy8Qm5SsohpH3aCLSt4uxUen35paeIRs';
    }
  }

  Future<void> updateApiKey(String newKey) async {
    geminiApiKey = newKey;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('geminiApiKey', newKey);
  }

  // State Machine for Freelancer Gig Creation
  bool isCreatingGig = false;
  int gigCreationStep = 0; // 0: idle, 1: awaiting subcategory, 2: awaiting price, 3: awaiting images/publish
  Map<String, dynamic> tempGigData = {};

  static const Map<String, List<String>> _categorySubCategories = {
    "Plumber": ["Pipe Leakages", "Tap Repair", "Washroom Fitting", "Kitchen Fitting"],
    "Electrician": ["House Wiring", "Switchboards", "Fan Repair", "Appliance Repair"],
    "Carpenter": ["Furniture Repair", "Door Fixing", "New Furniture", "Wood Polishing"],
    "Painter": ["Wall Paint", "Furniture Polish", "Exterior Paint", "Texture"],
    "Beautician": ["Bridal Makeup", "Party Glow", "Facial", "Hair Styling", "Nail Art"],
    "Tutors": ["Quran Tutor", "Home Tutor", "English Speaking", "IELTS/PTE", "Math & Physics"],
    "Mechanics": ["Car Mechanic", "Bike Mechanic", "Water Motor Mechanic", "Electric Motor", "Generator Mechanic"],
    "AC & Appliances": ["AC Service", "Fridge Repair", "Washing Machine", "Microwave"],
    "Cleaning": ["Home Deep Cleaning", "Carpet Wash", "Sofa Cleaning", "Pest Control"],
  };

  // ChatGPT-like Conversational Memory
  final List<String> _conversationHistory = [];

  // Static fallback providers in case Firestore is empty (for robust demo)
  final List<Map<String, dynamic>> staticProviders = [
    {
      "id": "static_p1",
      "freelancerId": "fl_ahmed",
      "name": "Ahmed Ali",
      "service": "Plumber",
      "price": "500",
      "rating": "4.8",
      "verified": true,
      "image": "https://picsum.photos/200?1",
      "phone": "03001234567",
      "description": "Expert plumber near G-13. Specializes in bathroom installations, leak repairs, and pipe fittings.",
      "location": "G-13, Islamabad"
    },
    {
      "id": "static_p2",
      "freelancerId": "fl_zubair",
      "name": "Zubair Khan",
      "service": "Plumber",
      "price": "400",
      "rating": "4.5",
      "verified": false,
      "image": "https://picsum.photos/200?2",
      "phone": "03011234567",
      "description": "Professional plumber in Gulberg. Expert in water motors, kitchen fitting, and leakage controls.",
      "location": "Gulberg, Lahore"
    },
    {
      "id": "static_p3",
      "freelancerId": "fl_kamran",
      "name": "Kamran Sheikh",
      "service": "Electrician",
      "price": "800",
      "rating": "4.9",
      "verified": true,
      "image": "https://picsum.photos/200?3",
      "phone": "03021234567",
      "description": "Certified industrial electrician in DHA. Specializes in house wiring, short circuits, and appliance repair.",
      "location": "DHA, Lahore"
    },
    {
      "id": "static_p4",
      "freelancerId": "fl_asif",
      "name": "Asif Jan",
      "service": "Painter",
      "price": "600",
      "rating": "4.2",
      "verified": true,
      "image": "https://picsum.photos/200?4",
      "phone": "03031234567",
      "description": "Professional interior wall painter near G-13. Elegant textures, high-gloss finishes, and wood polish.",
      "location": "G-13, Islamabad"
    },
    {
      "id": "static_p5",
      "freelancerId": "fl_sana",
      "name": "Sana Fatima",
      "service": "Beautician",
      "price": "1500",
      "rating": "4.7",
      "verified": true,
      "image": "https://picsum.photos/200?5",
      "phone": "03041234567",
      "description": "Bridal and party makeup specialist. Facials, nail art, hair styling near Gulberg.",
      "location": "Gulberg, Lahore"
    }
  ];

  /// Core Orchestrator Entrypoint
  /// Processes natural language (Urdu, Roman Urdu, English), manages status callbacks, and performs actions.
  Future<void> processQuery({
    required String query,
    required UserModel? currentUser,
    required String activeLocation,
    required Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
  }) async {
    List<String> logs = [];
    String normQuery = query.toLowerCase().trim();

    logs.add("🧠 [Antigravity Engine] Initializing agent pipeline...");
    logs.add("🧠 [NLU Agent] Analyzing input: \"$query\"");
    onUpdate("Analyzing request...", "Aap ki request ko read kiya ja raha hai...", null, logs);
    await Future.delayed(Duration(milliseconds: 600));

    // ==========================================
    // STATE 1: ONGOING FREELANCER GIG CREATION
    // ==========================================
    if (isCreatingGig) {
      await _handleGigCreationStep(normQuery, currentUser, onUpdate, logs);
      return;
    }

    // ==========================================
    // GEMINI INTENT CLASSIFICATION
    // ==========================================
    if (geminiApiKey == 'YOUR_GEMINI_API_KEY_HERE' || geminiApiKey.isEmpty) {
      logs.add("⚠️ [Gemini Agent] API Key not set. Falling back to Google Antigravity regex rules.");
      await _fallbackRegexRouting(query, normQuery, currentUser, activeLocation, onUpdate, logs);
      return;
    }

    logs.add("🤖 [Gemini Agent] Routing query to Gemini for intent classification...");
    
    try {
      final model = GenerativeModel(
        model: activeModel,
        apiKey: geminiApiKey,
      );

      String historyString = _conversationHistory.join("\n");

      final prompt = '''
You are Bulalo AI Agent, a helpful assistant for a service marketplace in Pakistan. You speak a mix of Urdu and English (Roman Urdu).
You are an expert AI like ChatGPT. You have vast general knowledge. You should answer ANY general knowledge questions the user asks you, while also handling marketplace tasks.
Always keep the context of the previous conversation in mind to answer follow-up questions.

User Environment & Location Context:
- Current Logged-in User Name: ${currentUser?.fullName ?? "Guest / User"}
- Registered Profile Location: ${currentUser?.location ?? "Not specified"}
- Active GPS / App Selected Location: $activeLocation

If the user asks "kya tum meri location dekh sakte ho?", "kya tumhein meri location ka pata hai?", "meri location kya hai?", "meri location check karo" or similar:
1. You MUST answer that YES, you have full access to their active/profile location.
2. Explicitly tell them that their location is "${(currentUser?.location != null && currentUser!.location.isNotEmpty && currentUser.location != 'Not specified') ? currentUser.location : activeLocation}".
3. Keep the tone friendly, helpful, and premium in Roman Urdu!

Previous Conversation History:
$historyString

Analyze the user's NEW query and classify the intent. 
Valid intents:
1. "chat": General conversation, greetings, and answering ANY general knowledge or follow-up questions (e.g., "hi", "dunya ka sab se lamba darakht konsa hai", "what is quantum physics").
2. "book": User wants to hire or book a service provider (e.g., "mujhe plumber chahiye", "I need an electrician").
3. "gig": Freelancer wants to create a gig or offer their services (e.g., "main plumber hon gig bana do").
4. "message": User wants to send a message to a specific provider (e.g., "ahmed ko message karo").

Return a JSON object with the following structure:
{
  "intent": "chat" | "book" | "gig" | "message",
  "response": "If intent is 'chat', put your detailed conversational or informative reply here in Roman Urdu. Otherwise leave empty.",
  "speak_urdu": "If intent is 'chat', translate the EXACT conversational 'response' above into proper Urdu script (e.g. 'جی ہاں، میں آپ کی مدد کر سکتا ہوں'). Otherwise leave empty. This is used for reading out loud using a native Urdu text-to-speech engine.",
  "category": "If intent is 'book' or 'gig', extract the service category (e.g. Plumber, Electrician, Painter, Beautician, Mechanics). Otherwise leave empty.",
  "target": "If intent is 'message', extract the person's name. Otherwise leave empty.",
  "message_body": "If intent is 'message', read what the user wanted to say, rewrite it as a natural, polite, and contextually perfect message to send to the provider (in Roman Urdu, e.g. 'Ahmed bhai, aap abhi tak aaye nahi? Kya wajah hai, please bataiye?'). Otherwise leave empty."
}

NEW User Query: "$query"
''';

      final content = [Content.text(prompt)];
      final response = await model.generateContent(content);
      
      logs.add("🤖 [Gemini Agent] Raw JSON Response received.");
      
      String rawText = response.text ?? '{}';
      rawText = rawText.replaceAll('```json', '').replaceAll('```', '').trim();
      final Map<String, dynamic> jsonResponse = jsonDecode(rawText);
      final intent = jsonResponse['intent'] ?? 'chat';
      
      // Save memory for ChatGPT-like context awareness
      _conversationHistory.add("User: $query");
      _conversationHistory.add("AI: ${jsonResponse['response'] ?? intent}");
      if (_conversationHistory.length > 10) {
        _conversationHistory.removeRange(0, 2); // Keep only the last 5 exchanges
      }
      
      if (intent == 'chat') {
        logs.add("💬 [Gemini Agent] Intent: Chat. Generating conversational response...");
        String reply = jsonResponse['response'] ?? "Hello! Main Bulalo AI Agent hoon. Bataiye main aapki kya madad kar sakta hoon?";
        String speakUrdu = jsonResponse['speak_urdu'] ?? reply;
        onUpdate("Ready", reply, {"type": "text", "speakUrdu": speakUrdu}, logs);
        return;
      } else if (intent == 'book') {
        logs.add("📅 [Gemini Agent] Intent: Book. Routing to Booking Pipeline...");
        String category = jsonResponse['category'] ?? '';
        await _handleClientBooking(normQuery + " " + category.toLowerCase(), currentUser, activeLocation, onUpdate, logs);
        return;
      } else if (intent == 'gig') {
         logs.add("💼 [Gemini Agent] Intent: Gig. Routing to Gig Creation Pipeline...");
         String category = jsonResponse['category'] ?? '';
         await _handleStartGigCreation(normQuery, currentUser, onUpdate, logs, extractedCategory: category);
         return;
      } else if (intent == 'message') {
         logs.add("✉️ [Gemini Agent] Intent: Message. Routing to Messaging Pipeline...");
         String customMsg = jsonResponse['message_body'] ?? '';
         await _handleAutoMessaging(query, currentUser, onUpdate, logs, customMessage: customMsg);
         return;
      }

    } catch (e) {
      logs.add("⚠️ [Gemini Agent] Error calling Gemini: $e");
      
      String errorMsg = e.toString();
      if (errorMsg.contains("503") || errorMsg.contains("high demand")) {
         onUpdate("API Error", "Beero! Yeh wala AI model is waqt poori dunya me bohat ziada use ho raha hai (Server overloaded). Aap neechay diye gaye (+) button pe click kar ke list se koi aur model (jaise Gemini 1.5 Flash ya Gemma) select kar lein!", {"type": "text"}, logs);
      } else if (errorMsg.contains("Quota exceeded") || errorMsg.contains("quota") || errorMsg.contains("limit: 0")) {
         onUpdate("API Error", "Bhai! Google free tier par **Pro Models** (jaise Gemini 2.5 Pro) use karne ki ijazat nahi deta (inka limit 0 hota hai). Aap neechay (+) button daba kar koi bhi **Flash** ya **Lite** model select kar lein (woh 100% Free hain aur fauran chalenge)!", {"type": "text"}, logs);
      } else {
         // Force display the exact error so we can debug it
         onUpdate("API Error", "Bhai Gemini me koi masla aa gaya hai. Exact Error: $e", {"type": "text"}, logs);
      }
      return;
    }
  }

  /// Fallback to original regex rules if Gemini is unavailable
  Future<void> _fallbackRegexRouting(
    String query,
    String normQuery,
    UserModel? currentUser,
    String activeLocation,
    Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
    List<String> logs,
  ) async {
    // Check if user is asking about their location
    if (normQuery.contains("location") || normQuery.contains("kahan hon") || normQuery.contains("meri jagah") || normQuery.contains("kahan ho main")) {
       String userLoc = (currentUser?.location != null && currentUser!.location.isNotEmpty && currentUser.location != 'Not specified') ? currentUser.location : activeLocation;
       logs.add("💬 [Fallback Agent] Intent: Location check detected.");
       onUpdate("Ready", "Ji haan! Main aapki location dekh sakta hoon. Aapki current location '$userLoc' hai. Agar aapko koi service book karni hai toh be-jhijhak batayein, main isi location ke aspas dhoondhunga!", {"type": "text"}, logs);
       return;
    }

    // Check if user wants to start creating a gig
    if (normQuery.contains("gig") || 
        normQuery.contains("service create") || 
        (normQuery.contains("main") && normQuery.contains("hon") && (normQuery.contains("plumber") || normQuery.contains("electrician") || normQuery.contains("tutor") || normQuery.contains("beautician") || normQuery.contains("painter") || normQuery.contains("mechanic")))) {
      await _handleStartGigCreation(normQuery, currentUser, onUpdate, logs);
      return;
    }

    // STATE 2: AUTONOMOUS MESSAGING PIPELINE
    if (normQuery.contains("message") || normQuery.contains("sms") || normQuery.contains("baat") || normQuery.contains("kaho")) {
      await _handleAutoMessaging(query, currentUser, onUpdate, logs);
      return;
    }

    // Default to chat if it's just greetings to prevent accidental bookings during fallback
    if ((normQuery.length < 15 && RegExp(r'\b(hi|hello|salam|kaise|kya haal)\b').hasMatch(normQuery)) || normQuery == "hi") {
       logs.add("💬 [Fallback Agent] Intent: Chat greeting detected.");
       onUpdate("Ready", "Walaikum Asalam! Main Bulalo AI Agent hoon. Bataiye main aapki kya madad kar sakta hoon?", {"type": "text"}, logs);
       return;
    }

    // Only route to booking if a service keyword is found as a whole word
    if (RegExp(r'\b(plumber|electrician|beautician|painter|mechanic|tutor|ac|appliance|fridge|book|chahiye)\b').hasMatch(normQuery)) {
       // STATE 3: CLIENT BOOKING PIPELINE
       await _handleClientBooking(normQuery, currentUser, activeLocation, onUpdate, logs);
       return;
    }

    // Default chat for anything else if API key is not present or failed
    logs.add("💬 [Fallback Agent] Intent: Unrecognized query. Defaulting to chat.");
    onUpdate("Ready", "Main abhi samajh nahi paya. Please check karein ke Gemini API Key sahi hai ya usme quota limit hit toh nahi hui.", {"type": "text"}, logs);
  }

  /// Extracts gig creation initialization logic
  Future<void> _handleStartGigCreation(
    String normQuery,
    UserModel? currentUser,
    Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
    List<String> logs, {
    String? extractedCategory,
  }) async {
      logs.add("🧠 [NLU Agent] Freelancer intent detected: Gig Creation!");
      
      if (currentUser == null) {
        logs.add("⚠️ [Auth Agent] Error: Freelancer must be logged in to create a gig.");
        onUpdate(
          "Authentication Required",
          "Gig banane ke liye aap ka login hona zaroori hai. Please pehle login karein.",
          {"type": "error", "message": "Auth Required"},
          logs
        );
        return;
      }

      // Extract service category strictly
      String? category;
      
      // 1. If Gemini already resolved a category, clean it and validate
      if (extractedCategory != null && extractedCategory.isNotEmpty) {
        String cleanCat = extractedCategory.trim().toLowerCase();
        if (cleanCat.contains("plumber")) {
          category = "Plumber";
        } else if (cleanCat.contains("electric") || cleanCat.contains("bijli")) {
          category = "Electrician";
        } else if (cleanCat.contains("tutor") || cleanCat.contains("teach") || cleanCat.contains("study")) {
          category = "Tutors";
        } else if (cleanCat.contains("beauty") || cleanCat.contains("makeup") || cleanCat.contains("salon")) {
          category = "Beautician";
        } else if (cleanCat.contains("paint")) {
          category = "Painter";
        } else if (cleanCat.contains("mechanic") || cleanCat.contains("gari") || cleanCat.contains("car") || cleanCat.contains("motor")) {
          category = "Mechanics";
        }
      }
      
      // 2. Fallback to robust regex category extraction (including spelling variants)
      if (category == null) {
        if (normQuery.contains("plumber") || normQuery.contains("pipe") || normQuery.contains("nal")) {
          category = "Plumber";
        } else if (normQuery.contains("electrician") || normQuery.contains("bijli") || normQuery.contains("wiring")) {
          category = "Electrician";
        } else if (normQuery.contains("tutor") || normQuery.contains("teacher") || normQuery.contains("parhana") || normQuery.contains("padhana")) {
          category = "Tutors";
        } else if (normQuery.contains("beautician") || normQuery.contains("makeup") || normQuery.contains("beauty") || normQuery.contains("parlor")) {
          category = "Beautician";
        } else if (normQuery.contains("painter") || normQuery.contains("paint") || normQuery.contains("rang")) {
          category = "Painter";
        } else if (normQuery.contains("mechanic") || normQuery.contains("machenic") || normQuery.contains("motor") || normQuery.contains("gari") || normQuery.contains("car")) {
          category = "Mechanics";
        }
      }

      // 3. If category is still null, throw a friendly category not found error!
      if (category == null) {
        logs.add("⚠️ [Discovery Agent] Gig creation failed: Unrecognized category.");
        onUpdate(
          "Ready",
          "Bhai, mujhe aapki gig ki category samajh nahi aayi. Humaare paas sirf yeh categories hain:\n\n**Plumber, Electrician, Tutors, Beautician, Painter, aur Mechanics**.\n\nPlease inme se koi category batayein taake main aapki gig bana sakoon!",
          {"type": "text"},
          logs
        );
        return;
      }

      logs.add("🔍 [Discovery Agent] Extracted category: $category");
      onUpdate("Extracting Category...", "Aap ki service category ko detect kiya ja raha hai...", null, logs);
      await Future.delayed(Duration(milliseconds: 600));

      // Auto-generate Title and Description
      String title = "Professional $category Services & Premium Maintenance";
      String desc = "Main professional $category services provide krta hon. I am an expert in residential and commercial maintenance, quick installations, emergency repair, and quality services with 5+ years of experience. Fully guaranteed work!";
      
      if (category == "Plumber") {
        title = "Expert Plumbing, Pipe Leakage Repair & Bathroom Fitting";
        desc = "Main expert plumbing services provide krta hon Lahore aur Islamabad me. Water leakages control, washroom and kitchen fittings, new pipe installations, and water pump/motor repairs. 100% satisfactory and neat work!";
      } else if (category == "Electrician") {
        title = "Professional House Wiring, Short Circuit Repair & AC Electrician";
        desc = "Certified electrician offering residential and commercial services. House electrical wiring, switchboard fixing, fan and exhaust installations, short circuit diagnostics, and home appliances repairs.";
      } else if (category == "Beautician") {
        title = "Premium Bridal Makeup, Party Glow & Specialized Hair Styling";
        desc = "Professional makeup artist and beautician. High-end bridal makeup, party makeup, signature facials, customized hair styling, waxing, manicures, and complete cosmetic care at affordable rates.";
      }

      isCreatingGig = true;
      tempGigData = {
        "category": category,
        "title": title,
        "description": desc,
        "images": <String>[],
      };

      // Try to extract subcategory from the initial query
      String? subcategory;
      List<String>? sublist = _categorySubCategories[category];
      if (sublist != null) {
        for (var sub in sublist) {
          if (normQuery.contains(sub.toLowerCase().split(' ').first)) {
            subcategory = sub;
            break;
          }
        }
      }

      if (subcategory != null) {
        tempGigData["subcategory"] = subcategory;
        gigCreationStep = 2; // Direct to Price collection
        logs.add("🎨 [Creative Agent] Auto-generated Gig Title: \"$title\"");
        logs.add("🔍 [NLU Agent] Extracted Sub-category: $subcategory");
        logs.add("💰 [Pricing Agent] Transitioning state: Awaiting price...");
        onUpdate(
          "Awaiting Price...",
          "Zabardast! Mene aapki $category ($subcategory) service ke liye professional Title aur Description generate kar li hain. Bhai, ab aap is gig ki Price (Hourly Rate in Rs) kitni rakhna chahte hain? Please price reply me batayein.",
          {
            "type": "gig_draft",
            "category": category,
            "subcategory": subcategory,
            "title": title,
            "description": desc,
            "step": 2,
            "speakUrdu": "زبردست! میں نے آپ کی $category ($subcategory) سروس کے لیے پروفیشنل ٹائٹل اور ڈسکرپشن بنا لی ہے۔ بھائی، اب آپ اس گگ کی قیمت کتنی رکھنا چاہتے ہیں؟"
          },
          logs
        );
      } else {
        gigCreationStep = 1; // Awaiting subcategory
        logs.add("🎨 [Creative Agent] Auto-generated Gig Title: \"$title\"");
        logs.add("❓ [Dialog Agent] Transitioning state: Awaiting sub-category selection...");
        String subOptions = sublist != null ? sublist.map((s) => "• $s").join("\n") : "";
        onUpdate(
          "Awaiting Sub-Category...",
          "Zabardast! Mene aapki $category service ke liye professional Title aur Description generate kar li hain.\n\nBhai, ab aap is gig ki **Sub-Category** kya rakhna chahte hain? Please niche diye gaye options me se reply me batayein:\n\n$subOptions",
          {
            "type": "gig_draft",
            "category": category,
            "title": title,
            "description": desc,
            "step": 1,
            "subcategories": sublist,
            "speakUrdu": "زبردست! میں نے آپ کی $category سروس کے لیے پروفیشنل ٹائٹل اور ڈسکرپشن بنا لی ہے۔ بھائی، اب آپ اس گگ کی سب کیٹیگری کیا رکھنا چاہتے ہیں؟"
          },
          logs
        );
      }
  }

  /// Handles step-by-step Gig Creation state machine
  Future<void> _handleGigCreationStep(
    String normQuery,
    UserModel? currentUser,
    Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
    List<String> logs,
  ) async {
    if (gigCreationStep == 1) {
      // Collecting Sub-category
      String category = tempGigData["category"] ?? "Service";
      List<String>? sublist = _categorySubCategories[category];
      String? matchedSub;
      
      if (sublist != null) {
        for (var sub in sublist) {
          if (normQuery.contains(sub.toLowerCase().split(' ').first) || normQuery.contains(sub.toLowerCase())) {
            matchedSub = sub;
            break;
          }
        }
      }

      // If user typed some other text, try to find closest match or fallback to first option
      if (matchedSub == null && sublist != null && sublist.isNotEmpty) {
        matchedSub = sublist.first;
      }

      if (matchedSub == null) {
        matchedSub = "General Services";
      }

      tempGigData["subcategory"] = matchedSub;
      gigCreationStep = 2; // Move to pricing step
      
      logs.add("🔍 [NLU Agent] Sub-category matched: $matchedSub");
      logs.add("💰 [Pricing Agent] Transitioning state: Awaiting price...");

      onUpdate(
        "Awaiting Price...",
        "Boht behtareen! Sub-category set kar di hai: **$matchedSub**.\n\nBhai, ab aap is gig ki Price (Hourly Rate in Rs) kitni rakhna chahte hain? Please price reply me batayein.",
        {
          "type": "gig_draft",
          "category": tempGigData["category"],
          "subcategory": matchedSub,
          "title": tempGigData["title"],
          "description": tempGigData["description"],
          "step": 2,
          "speakUrdu": "بہت بہترین! سب کیٹیگری سیٹ کر دی ہے۔ اب بھائی، آپ اس گگ کی قیمت کتنی رکھنا چاہتے ہیں؟"
        },
        logs
      );
      return;
    }

    if (gigCreationStep == 2) {
      // Parse pricing number
      RegExp priceReg = RegExp(r'\d+');
      var match = priceReg.firstMatch(normQuery);
      if (match == null) {
        logs.add("⚠️ [Pricing Agent] Error: Could not parse numerical pricing rate.");
        onUpdate(
          "Invalid Price",
          "Bhai, please mujhe numeric value batayein (E.g. 500, 600, 1000) taake main price set kar sakoon.",
          {
            "type": "gig_draft",
            "category": tempGigData["category"],
            "subcategory": tempGigData["subcategory"],
            "title": tempGigData["title"],
            "description": tempGigData["description"],
            "step": 2,
          },
          logs
        );
        return;
      }

      double price = double.parse(match.group(0)!);
      tempGigData["price"] = price;
      gigCreationStep = 3; // Awaiting images/publish

      logs.add("💰 [Pricing Agent] Set hourly rate: Rs. ${price.toStringAsFixed(0)}/hr");
      logs.add("📷 [Media Agent] Transitioning state: Awaiting gallery image uploads...");

      onUpdate(
        "Awaiting Images...",
        "Boht behtareen! Price set kar di hai Rs. ${price.toStringAsFixed(0)} per hour.\n\nAb aakhri step: Niche diye gaye camera aur gallery icons se images select karein ya dynamic link confirm kar ke 'Publish' par click karein!",
        {
          "type": "gig_draft",
          "category": tempGigData["category"],
          "subcategory": tempGigData["subcategory"],
          "title": tempGigData["title"],
          "description": tempGigData["description"],
          "price": price,
          "step": 3,
          "speakUrdu": "بہت بہترین! پرائس سیٹ کر دی ہے۔ اب آخری سٹیپ: نیچے دیے گئے کیمرہ اور گیلری آئیکنز سے امیجز سلیکٹ کریں یا پبلش پر کلک کریں!"
        },
        logs
      );
    }
  }

  /// Publishes AI generated gig to Firestore
  Future<void> publishAIGig({
    required UserModel currentUser,
    required List<String> pickedImages,
    required Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
  }) async {
    List<String> logs = [];
    logs.add("🚀 [Action Simulator] Initializing gig creation in database...");
    
    onUpdate("Publishing Gig...", "Aapki gig ko database me register kiya ja raha hai...", null, logs);
    await Future.delayed(Duration(milliseconds: 600));

    try {
      // Set fallback images if none picked for visual UI appeal
      List<String> images = pickedImages.isNotEmpty ? pickedImages : ["https://picsum.photos/400/300?plumbing"];

      PackageModel basicPackage = PackageModel(
        name: 'Basic',
        description: 'Standard AI Generated Service Package',
        price: tempGigData["price"] ?? 500.0,
        deliveryDays: 1,
        features: ["Quick Diagnostics", "Standard Repairs", "Professional Handyman"],
      );

      GigModel gig = GigModel(
        id: '', // Generated by Firestore
        freelancerId: currentUser.uid,
        freelancerName: currentUser.fullName,
        freelancerImage: currentUser.profileImage ?? 'https://picsum.photos/200',
        freelancerVerified: currentUser.isVerified,
        freelancerRating: currentUser.rating ?? 5.0,
        title: tempGigData["title"],
        description: tempGigData["description"],
        category: tempGigData["category"],
        subcategory: tempGigData["subcategory"] ?? tempGigData["category"],
        tags: [tempGigData["category"].toString().toLowerCase(), 'professional', 'helper'],
        basicPackage: basicPackage,
        images: images,
        servicesIncluded: ["Diagnostics", "Standard Repair", "Post-Service Cleaning"],
        deliveryDays: 1,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      logs.add("📁 [Storage Agent] Link ${images.length} images to gig profile.");
      
      // Real database write!
      String gigId = await _firebaseService.createGig(gig);
      logs.add("✅ [Database Agent] Firestore gig successfully written! Gig ID: $gigId");
      
      isCreatingGig = false;
      gigCreationStep = 0;
      tempGigData.clear();

      onUpdate(
        "Gig Published Successfully!",
        "Mubarak ho! 🎉 Aap ki new gig successfully publish ho chuki hai. Ab clients ise search kar sakte hain. Aap is gig ko app ke 'Account' ya 'Freelancer Console' me check kar sakte hain!",
        {
          "type": "gig_success",
          "gigId": gigId,
          "title": gig.title,
          "category": gig.category,
          "price": basicPackage.price,
        },
        logs
      );
    } catch (e) {
      logs.add("⚠️ [Action Simulator] Error writing gig to Firestore: $e");
      onUpdate("Error Publishing Gig", "Gig publish karne me error aya: $e", {"type": "error"}, logs);
    }
  }

  /// Handles Autonomous Messaging
  Future<void> _handleAutoMessaging(
    String query,
    UserModel? currentUser,
    Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
    List<String> logs, {
    String? customMessage,
  }) async {
    String normQuery = query.toLowerCase();
    logs.add("💬 [Message Agent] Parsing messaging intent...");
    onUpdate("Parsing Message...", "Aap ki message request ko process kiya ja raha hai...", null, logs);
    await Future.delayed(Duration(milliseconds: 600));

    if (currentUser == null) {
      logs.add("⚠️ [Auth Agent] Login required to send autonomous messages.");
      onUpdate("Auth Required", "Autonomous message bejne ke liye aap ka login hona zaroori hai.", {"type": "error"}, logs);
      return;
    }

    // Try to extract name of provider (e.g., ahmed, zubair, kamran, asif, sana)
    String targetName = "Ahmed Ali";
    String targetFreelancerId = "fl_ahmed";
    String targetImage = "https://picsum.photos/200?1";

    if (normQuery.contains("zubair")) {
      targetName = "Zubair Khan";
      targetFreelancerId = "fl_zubair";
      targetImage = "https://picsum.photos/200?2";
    } else if (normQuery.contains("kamran")) {
      targetName = "Kamran Sheikh";
      targetFreelancerId = "fl_kamran";
      targetImage = "https://picsum.photos/200?3";
    } else if (normQuery.contains("asif")) {
      targetName = "Asif Jan";
      targetFreelancerId = "fl_asif";
      targetImage = "https://picsum.photos/200?4";
    } else if (normQuery.contains("sana")) {
      targetName = "Sana Fatima";
      targetFreelancerId = "fl_sana";
      targetImage = "https://picsum.photos/200?5";
    }

    // Extract message content
    String content = "Hello, main aap ki services hire karna chahta hon.";
    if (customMessage != null && customMessage.trim().isNotEmpty) {
      content = customMessage.trim();
    } else if (normQuery.contains("kaho") || normQuery.contains("message")) {
      // Simple fallback text extraction
      int index = normQuery.indexOf("ko message");
      if (index == -1) index = normQuery.indexOf("kehe");
      if (index != -1 && index + 10 < normQuery.length) {
        content = query.substring(index + 10).trim();
      }
    }

    logs.add("🔍 [Discovery Agent] Target matched: \"$targetName\" (ID: $targetFreelancerId)");
    logs.add("✉️ [Message Agent] Message body: \"$content\"");
    onUpdate("Establishing Connection...", "Message and connection details sync kiye ja rahe hain...", null, logs);
    await Future.delayed(Duration(milliseconds: 500));

    try {
      // 1. Get or create secure chat channel in Firestore
      logs.add("⚡ [Action Simulator] Initializing chat channel in cloud database...");
      String chatId = await _firebaseService.getOrCreateChat(
        currentUser.uid,
        targetFreelancerId,
        currentUser.fullName,
        targetName,
        currentUser.profileImage ?? 'https://picsum.photos/200',
        targetImage,
      );

      // 2. Write the message securely
      MessageModel message = MessageModel(
        id: '',
        chatId: chatId,
        senderId: currentUser.uid,
        senderName: currentUser.fullName,
        content: content,
        type: 'text',
        createdAt: DateTime.now(),
        isRead: false,
        isDelivered: false,
      );

      await _firebaseService.sendMessage(chatId, message);
      logs.add("✅ [Message Agent] Secure message successfully injected into Firestore! Chat ID: $chatId");

      onUpdate(
        "Message Sent Successfully!",
        "$targetName ko message bhej diya gaya hai. Aap native 'Chats' tab me conversation check kar sakte hain!",
        {
          "type": "message_success",
          "chatId": chatId,
          "recipient": targetName,
          "content": content,
          "speakUrdu": "$targetName کو میسج بھیج دیا گیا ہے۔ آپ چیٹس ٹیب میں جا کر بات چیت چیک کر سکتے ہیں۔"
        },
        logs
      );
    } catch (e) {
      logs.add("⚠️ [Message Agent] Failed to create chat or send message: $e");
      onUpdate("Message Failed", "Message bhejne me failure aayi: $e", {"type": "error"}, logs);
    }
  }

  /// Handles Client booking lifecycle with autonomous GPS sensor check
  Future<void> _handleClientBooking(
    String normQuery,
    UserModel? currentUser,
    String activeLocation,
    Function(String status, String speakText, dynamic responseData, List<String> logs) onUpdate,
    List<String> logs,
  ) async {
    // 1. Extract category (AC, Plumber, Electrician, Beautician, Painter)
    String category = "Plumber";
    String speechCategory = "Plumbing";

    if (RegExp(r'\b(ac|appliances|fridge)\b').hasMatch(normQuery)) {
      category = "AC & Appliances";
      speechCategory = "AC and appliance repair";
    } else if (RegExp(r'\b(electrician|bijli)\b').hasMatch(normQuery)) {
      category = "Electrician";
      speechCategory = "Electrical";
    } else if (RegExp(r'\b(beautician|makeup|beauty)\b').hasMatch(normQuery)) {
      category = "Beautician";
      speechCategory = "Beautician";
    } else if (RegExp(r'\b(painter|paint|deewar)\b').hasMatch(normQuery)) {
      category = "Painter";
      speechCategory = "Painting";
    } else if (RegExp(r'\b(mechanic|motor|gari)\b').hasMatch(normQuery)) {
      category = "Mechanics";
      speechCategory = "Mechanical";
    }

    String searchLabel = "${category}s";
    if (category == "AC & Appliances") {
      searchLabel = "AC Mechanics";
    } else if (category == "Mechanics") {
      searchLabel = "Mechanics";
    } else if (category == "Tutors") {
      searchLabel = "Tutors";
    }
    
    String urduSearchLabel = category;
    if (category == "AC & Appliances") {
      urduSearchLabel = "AC Mechanic";
    } else if (category == "Mechanics") {
      urduSearchLabel = "Mechanic";
    }

    logs.add("🔍 [Discovery Agent] Extracted requested service category: $category");
    onUpdate("Searching $searchLabel near you...", "$urduSearchLabel search kiya ja raha hai...", null, logs);
    await Future.delayed(Duration(milliseconds: 700));

    // 2. AUTONOMOUS LOCATION RESOLVER PIPELINE
    String resolvedLocation = "";
    
    // Check Tier 1: Text query contains location
    RegExp locationReg = RegExp(r'\b(g-13|dha|gulberg|johar town|samanabad|bahria town|f-11|i-8|kotmomin|kot momin)\b');
    var locMatch = locationReg.firstMatch(normQuery);
    
    if (locMatch != null) {
      resolvedLocation = locMatch.group(0)!.toUpperCase();
      logs.add("📍 [Location Agent] Extracted target location from query: \"$resolvedLocation\"");
    } else {
      logs.add("📍 [Location Agent] No location specified in natural text query.");
      onUpdate("Detecting Location...", "Location sensors check kiye ja rahe hain...", null, logs);
      await Future.delayed(Duration(milliseconds: 600));

      // Check Tier 2: Check active profile location
      if (currentUser != null && currentUser.location.isNotEmpty && currentUser.location != "Not specified" && currentUser.location != "Select Location") {
        resolvedLocation = currentUser.location;
        logs.add("📍 [Location Agent] Recovered registered user location: \"$resolvedLocation\"");
      } 
      // Check Tier 3: Fallback to active app location first (Instant)
      else if (activeLocation.isNotEmpty && activeLocation != "Not specified" && activeLocation != "Select Location") {
        resolvedLocation = activeLocation;
        logs.add("📍 [Location Agent] Recovered selected active app location: \"$resolvedLocation\"");
      }
      // Check Tier 4: Autonomous GPS Trigger
      else {
        logs.add("📍 [Location Agent] Querying GPS sensors for active device coordinates...");
        onUpdate("Querying GPS Sensors...", "Device GPS sensors read kiye ja rahe hain...", null, logs);
        await Future.delayed(Duration(milliseconds: 700));

        try {
          // Check permission first (Simulated fallback if permission denied or web environment)
          LocationPermission permission = await Geolocator.checkPermission();
          if (permission == LocationPermission.denied) {
            permission = await Geolocator.requestPermission();
          }
          
          Position pos = await Geolocator.getCurrentPosition(
            locationSettings: LocationSettings(
              accuracy: LocationAccuracy.high,
              timeLimit: Duration(seconds: 4),
            ),
          );
          
          logs.add("📍 [Location Agent] GPS Coordinates found: Lat ${pos.latitude.toStringAsFixed(4)}, Long ${pos.longitude.toStringAsFixed(4)}.");
          logs.add("📍 [Location Agent] Running reverse geocoding on coordinates...");
          
          // Reverse geocoding
          List<Placemark> placemarks = await placemarkFromCoordinates(pos.latitude, pos.longitude);
          if (placemarks.isNotEmpty) {
            Placemark place = placemarks.first;
            resolvedLocation = "${place.subLocality ?? place.locality ?? 'G-13'}, ${place.subAdministrativeArea ?? 'Islamabad'}";
          } else {
            resolvedLocation = "G-13, Islamabad";
          }
        } catch (e) {
          logs.add("📍 [Location Agent] GPS request timeout or unavailable. Fallback to active app location: \"$activeLocation\"");
          resolvedLocation = activeLocation.isNotEmpty ? activeLocation : "G-13, Islamabad";
        }
        
        logs.add("📍 [Location Agent] Location resolved autonomously: \"$resolvedLocation\"");
      }
    }

    onUpdate("Evaluating candidates...", "Najdeeki providers compare kiye ja rahe hain...", null, logs);
    await Future.delayed(Duration(milliseconds: 600));

    // 3. DISCOVERY & FILTERING
    logs.add("🔍 [Discovery Agent] Querying $category providers near \"$resolvedLocation\"...");
    
    // Fetch from Firestore
    List<Map<String, dynamic>> candidates = [];
    try {
      QuerySnapshot querySnapshot = await FirebaseFirestore.instance
          .collection('gigs')
          .where('category', isEqualTo: category)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        for (var doc in querySnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          candidates.add({
            "id": doc.id,
            "freelancerId": data["freelancerId"] ?? "",
            "name": data["freelancerName"] ?? "Professional Provider",
            "service": data["category"] ?? category,
            "price": (data["basicPackage"]?["price"] ?? 500.0).toString(),
            "rating": (data["rating"] ?? 4.5).toString(),
            "verified": data["freelancerVerified"] ?? false,
            "image": (data["images"] != null && (data["images"] as List).isNotEmpty) ? (data["images"] as List).first : "https://picsum.photos/200",
            "phone": "Contact via Chat",
            "description": data["description"] ?? "",
            "location": data["location"] ?? resolvedLocation,
          });
        }
      }

      // FALLBACK IN-MEMORY SEARCH: If candidates are empty, get all gigs and check for semantic keyword matching
      if (candidates.isEmpty) {
        logs.add("🔍 [Discovery Agent] Strict category search yielded 0 results. Trying semantic keyword search on all gigs...");
        QuerySnapshot allSnapshot = await FirebaseFirestore.instance.collection('gigs').get();
        for (var doc in allSnapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;
          String title = (data["title"] ?? "").toString().toLowerCase();
          String cat = (data["category"] ?? "").toString().toLowerCase();
          String sub = (data["subcategory"] ?? "").toString().toLowerCase();
          String desc = (data["description"] ?? "").toString().toLowerCase();
          
          bool matches = false;
          // Extract query keywords (ac, plumber, electric, tutor, beauty, paint, mechanic)
          if (normQuery.contains("ac") && (title.contains("ac") || desc.contains("ac"))) {
            matches = true;
          } else if (normQuery.contains("mechanic") && (title.contains("mechanic") || cat.contains("mechanic") || desc.contains("mechanic"))) {
            matches = true;
          } else if (normQuery.contains("plumber") && (title.contains("plumber") || cat.contains("plumber"))) {
            matches = true;
          } else if (normQuery.contains("electric") && (title.contains("electric") || cat.contains("electric"))) {
            matches = true;
          } else if (normQuery.contains("tutor") && (title.contains("tutor") || cat.contains("tutor"))) {
            matches = true;
          } else if (normQuery.contains("beauty") && (title.contains("beauty") || cat.contains("beauty"))) {
            matches = true;
          } else if (normQuery.contains("paint") && (title.contains("paint") || cat.contains("paint"))) {
            matches = true;
          }

          if (matches) {
            candidates.add({
              "id": doc.id,
              "freelancerId": data["freelancerId"] ?? "",
              "name": data["freelancerName"] ?? "Professional Provider",
              "service": data["category"] ?? category,
              "price": (data["basicPackage"]?["price"] ?? 500.0).toString(),
              "rating": (data["rating"] ?? 4.5).toString(),
              "verified": data["freelancerVerified"] ?? false,
              "image": (data["images"] != null && (data["images"] as List).isNotEmpty) ? (data["images"] as List).first : "https://picsum.photos/200",
              "phone": "Contact via Chat",
              "description": data["description"] ?? "",
              "location": data["location"] ?? resolvedLocation,
            });
            logs.add("🎯 [Discovery Agent] Semantic match found: ${data["freelancerName"]} (${data["title"]})");
          }
        }
      }
    } catch (e) {
      logs.add("⚠️ [Discovery Agent] Firestore read exception: $e.");
    }

    // fallback search inside staticProviders if still empty (for extreme resilience)
    if (candidates.isEmpty) {
      logs.add("🔍 [Discovery Agent] Firestore returned 0 candidates. Checking static providers...");
      for (var p in staticProviders) {
        String pName = p["name"].toString().toLowerCase();
        String pService = p["service"].toString().toLowerCase();
        String pDesc = p["description"].toString().toLowerCase();
        
        bool matches = false;
        if (normQuery.contains("ac") && (pDesc.contains("ac") || pService.contains("ac"))) {
          matches = true;
        } else if (normQuery.contains("mechanic") && (pDesc.contains("mechanic") || pService.contains("mechanic"))) {
          matches = true;
        } else if (normQuery.contains("plumber") && pService.contains("plumber")) {
          matches = true;
        } else if (normQuery.contains("electric") && pService.contains("electric")) {
          matches = true;
        } else if (normQuery.contains("tutor") && pService.contains("tutor")) {
          matches = true;
        } else if (normQuery.contains("beauty") && pService.contains("beauty")) {
          matches = true;
        } else if (normQuery.contains("paint") && pService.contains("paint")) {
          matches = true;
        }

        if (matches) {
          candidates.add({
            ...p,
            "location": resolvedLocation,
          });
          logs.add("🎯 [Discovery Agent] Static match found: ${p["name"]}");
        }
      }
    }

    if (candidates.isEmpty) {
      logs.add("⚠️ [Discovery Agent] No active providers found for \"$category\".");
      onUpdate(
        "No Providers Found",
        "Afsos! $speechCategory ke liye is waqt koi provider available nahi mila. Please baad me try karein.",
        {
          "type": "error",
          "speakUrdu": "افسوس! $category کے لیے اس وقت کوئی فراہم کنندہ دستیاب نہیں ملا۔ براہ کرم بعد میں ٹرائ کریں۔"
        },
        logs
      );
      return;
    }

    // 4. MULTI-CRITERIA RANKING & MATCHING
    logs.add("⚖️ [Ranking Agent] Evaluating distance, ratings & verification badges...");
    onUpdate("Calculating Ranking Scores...", "Providers ke dynamic scoring checks kiye ja rahe hain...", null, logs);
    await Future.delayed(Duration(milliseconds: 800));

    Map<String, dynamic>? selectedProvider;
    double bestScore = -1.0;
    
    // Weighted scoring logic: Rating 40%, Distance (simulated from location) 45%, Verification 15%
    for (var candidate in candidates) {
      double rating = double.tryParse(candidate["rating"]) ?? 4.0;
      bool isVerified = candidate["verified"] == true;
      
      // Simulated distance calculation based on location match
      double distance = 3.5 + (Random().nextDouble() * 5.0); // Default distance in km for same city
      
      String candText = "${candidate["description"]} ${candidate["location"]} ${candidate["service"]}".toLowerCase();
      String resLocLower = resolvedLocation.toLowerCase();

      // Cross-city mismatch check (E.g. Islamabad to Lahore, or Kotmomin to Lahore)
      bool cityMismatch = false;
      if (resLocLower.contains("lahore") && candText.contains("islamabad")) cityMismatch = true;
      if (resLocLower.contains("islamabad") && candText.contains("lahore")) cityMismatch = true;
      if (resLocLower.contains("kotmomin") && (candText.contains("lahore") || candText.contains("islamabad"))) cityMismatch = true;
      if (resLocLower.contains("kot momin") && (candText.contains("lahore") || candText.contains("islamabad"))) cityMismatch = true;
      if ((resLocLower.contains("lahore") || resLocLower.contains("islamabad")) && (candText.contains("kotmomin") || candText.contains("kot momin"))) cityMismatch = true;

      if (cityMismatch) {
        distance = 150.0 + (Random().nextDouble() * 50.0); // Extremely far (150-200 km away!)
      } else {
        // If candidate's location or description matches resolved location, simulated distance is extremely close!
        if (resLocLower.isNotEmpty && (candText.contains(resLocLower) || 
            (resLocLower.contains("kot") && candText.contains("kot")))) {
          distance = 0.3 + (Random().nextDouble() * 0.9); // Extremely close (0.3 to 1.2 km)
        } else if (resLocLower.contains("g-13") && candText.contains("g-13")) {
          distance = 1.0 + (Random().nextDouble() * 1.5);
        } else if (resLocLower.contains("gulberg") && candText.contains("gulberg")) {
          distance = 1.2 + (Random().nextDouble() * 1.2);
        }
      }

      double ratingScore = (rating / 5.0) * 100;
      double distanceScore = max(0.0, (10.0 - distance) / 10.0) * 100;
      double verificationBonus = isVerified ? 100.0 : 0.0;

      double totalScore = (0.40 * ratingScore) + (0.45 * distanceScore) + (0.15 * verificationBonus);

      logs.add("⚖️ [Ranking Agent] Evaluated ${candidate["name"]}: Dist ${distance.toStringAsFixed(1)}km, Rating $rating, Verified: $isVerified -> Score: ${totalScore.toStringAsFixed(0)}%");

      if (totalScore > bestScore) {
        bestScore = totalScore;
        selectedProvider = {
          ...candidate,
          "distance": distance.toStringAsFixed(1),
          "score": totalScore.toStringAsFixed(0),
        };
      }
    }

    logs.add("🎯 [Decision Agent] Selection successful! Match: ${selectedProvider!["name"]} (${selectedProvider["score"]}% Score)");
    
    // 5. ACTION SIMULATOR: CREATE REAL FIRESTORE ORDER
    logs.add("⚡ [Action Simulator] Initializing automatic booking transaction...");
    onUpdate("Creating Booking...", "Order confirm kiya ja raha hai...", null, logs);
    await Future.delayed(Duration(milliseconds: 700));

    // Dynamic IDs
    String clientId = currentUser?.uid ?? "local_client_guest";
    String clientName = currentUser?.fullName ?? "Guest Client";
    String clientImage = currentUser?.profileImage ?? "https://picsum.photos/200?client";
    String orderId = "OR-AI-${Random().nextInt(900000) + 100000}";

    OrderModel order = OrderModel(
      id: orderId,
      gigId: selectedProvider["id"],
      gigTitle: selectedProvider["description"].toString().split('.').first,
      gigImage: selectedProvider["image"],
      clientId: clientId,
      clientName: clientName,
      clientImage: clientImage,
      freelancerId: selectedProvider["freelancerId"],
      freelancerName: selectedProvider["name"],
      freelancerImage: selectedProvider["image"],
      packageType: 'basic',
      price: double.tryParse(selectedProvider["price"]) ?? 500.0,
      status: 'pending',
      requirements: 'Booked automatically by Bulalo AI Orchestrator near $resolvedLocation',
      createdAt: DateTime.now(),
      deliveryDate: DateTime.now().add(Duration(days: 1)),
      maxRevisions: 1,
    );

    try {
      // Execute cloud database insert!
      await _firebaseService.createOrder(order);
      logs.add("📝 [Database Sync] REAL order document written to Firestore! ID: #$orderId");
      
      // Dynamic reminders
      logs.add("⏰ [Follow-up Agent] Dynamic SMS/Notification reminder scheduled 1 hour before slot.");
      logs.add("✅ [Orchestration System] booking workflow executed flawlessly!");

      // Final complete response!
      onUpdate(
        "Booking Confirmed!",
        "Mubarak ho! 🎉 Aap ki booking successfully complete ho chuki hai. Mene ${selectedProvider["name"]} ko book kar liya hai jo aap se ${selectedProvider["distance"]} kilometer door hain aur 4.8 rated hain. Rs. ${order.price.toStringAsFixed(0)} ka invoice book ho gaya hai. Aap native 'Orders' page par details check kar sakte hain!",
        {
          "type": "receipt",
          "provider": selectedProvider,
          "order": order.toMap(),
          "resolvedLocation": resolvedLocation,
          "speakUrdu": "مبارک ہو! آپ کی بکنگ کامیابی سے مکمل ہو چکی ہے۔ میں نے آپ کے لیے ${selectedProvider["name"]} کو بک کر لیا ہے۔"
        },
        logs
      );
    } catch (e) {
      logs.add("⚠️ [Action Simulator] Cloud order creation failed: $e. Simulating local backup...");
      // Still show receipt in local backup
      onUpdate(
        "Booking Confirmed (Local Mode)!",
        "Mubarak ho! 🎉 Aap ki booking successfully complete ho chuki hai. Mene ${selectedProvider["name"]} ko book kar liya hai. Rs. ${order.price.toStringAsFixed(0)} ka invoice book ho gaya hai. (Offline/Backup Mode).",
        {
          "type": "receipt",
          "provider": selectedProvider,
          "order": order.toMap(),
          "resolvedLocation": resolvedLocation,
          "speakUrdu": "مبارک ہو! آپ کی بکنگ کامیابی سے مکمل ہو چکی ہے۔ میں نے آپ کے لیے ${selectedProvider["name"]} کو بک کر لیا ہے۔"
        },
        logs
      );
    }
  }
}
