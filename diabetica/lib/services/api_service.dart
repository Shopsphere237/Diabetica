import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:image/image.dart' as img;
import 'push_service.dart';
import 'notification_service.dart';

/// Central service for all data access.
///
/// Auth + data live in Firebase (Auth + Firestore).
/// Two things still talk to the FastAPI backend over HTTP:
///   • /api/predict     — the TensorFlow retinal model
///   • password reset   — the 3-step OTP flow (/forgot-password, /verify-otp, /reset-password)
/// Both reach the backend through [backendBaseUrl].
class ApiService {
  // ── Backend (predict + OTP) ──────────────────────────────────────────────
  // For an untethered demo, set this to your cloudflared tunnel URL, e.g.
  //   https://something.trycloudflare.com
  // For the Android emulator against a local backend use http://10.0.2.2:8001
  static const String backendBaseUrl =
      'https://Jdyyy44-diabetica-backend.hf.space';

  static const Duration _timeout = Duration(seconds: 30);

  static FirebaseAuth get _auth => FirebaseAuth.instance;
  static FirebaseFirestore get _fs => FirebaseFirestore.instance;

  static String _uid() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw Exception('Not signed in');
    return uid;
  }

  static DocumentReference<Map<String, dynamic>> _userDoc() =>
      _fs.collection('users').doc(_uid());
  static CollectionReference<Map<String, dynamic>> _scans() =>
      _userDoc().collection('scans');
  static CollectionReference<Map<String, dynamic>> _symptoms() =>
      _userDoc().collection('symptoms');
  static CollectionReference<Map<String, dynamic>> _notifs() =>
      _userDoc().collection('notifications');

  /// Write an in-app notification doc AND fire a system (local) notification,
  /// so the bell list and the phone tray stay in sync for every event.
  static Future<void> _notify(
      {required String type,
      required String title,
      required String message}) async {
    try {
      await _notifs().add({
        'type': type,
        'title': title,
        'message': message,
        'read': false,
        'created_at': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
    await NotificationService.show(title: title, body: message);
  }

  /// Firestore Timestamp / value → string (matches the old backend shape).
  static String _ts(dynamic v) {
    if (v == null) return '';
    if (v is Timestamp) return v.toDate().toString();
    return v.toString();
  }

  // ── Local session cache (kept so screens reading getUser() still work) ─────
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
  }

  static Future<void> saveUser(Map<String, dynamic> user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('user_data', jsonEncode(user));
  }

  static Future<Map<String, dynamic>?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString('user_data');
    if (s == null) return null;
    return jsonDecode(s) as Map<String, dynamic>;
  }

  static Future<void> clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    await prefs.remove('user_data');
    await _auth.signOut();
  }

  // ── HTTP helpers (predict + OTP only) ──────────────────────────────────────
  static Map<String, dynamic> _parse(http.Response r) {
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode >= 400) {
      final detail = body['detail'] ?? 'Request failed (${r.statusCode})';
      throw Exception(detail);
    }
    return body;
  }

  // ── Auth (Firebase) ─────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> login(
      String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fbUser = cred.user!;
      final token = await fbUser.getIdToken() ?? '';

      final user = {
        'id': fbUser.uid,
        'name': fbUser.displayName ?? '',
        'email': fbUser.email ?? '',
      };

      await saveToken(token);
      await saveUser(user);
      await PushService.registerTokenForCurrentUser();
      await NotificationService.scheduleDailySymptomReminder();

      return {'access_token': token, 'token_type': 'bearer', 'user': user};
    } on FirebaseAuthException catch (e) {
      throw Exception(_authMessage(e));
    }
  }

  static Future<Map<String, dynamic>> signup(
      String name, String email, String password) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final fbUser = cred.user!;
      await fbUser.updateDisplayName(name);

      await _fs.collection('users').doc(fbUser.uid).set({
        'name': name,
        'email': email.trim(),
        'created_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      // Match the old flow: user returns to the login screen and signs in.
      await _auth.signOut();

      return {'message': 'User created successfully', 'user_id': fbUser.uid};
    } on FirebaseAuthException catch (e) {
      throw Exception(_authMessage(e));
    }
  }

  /// Sign in / sign up with Google via Firebase Auth.
  /// Returns the same shape as [login]. Creates the users/{uid} Firestore doc
  /// on first sign-in (same fields as [signup]).
  static Future<Map<String, dynamic>> signInWithGoogle() async {
    try {
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        throw Exception('Google sign-in cancelled');
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final cred = await _auth.signInWithCredential(credential);
      final fbUser = cred.user!;
      final token = await fbUser.getIdToken() ?? '';

      final user = {
        'id': fbUser.uid,
        'name': fbUser.displayName ?? '',
        'email': fbUser.email ?? '',
      };

      // First Google sign-in → create the user doc like signup does.
      final docRef = _fs.collection('users').doc(fbUser.uid);
      if (!(await docRef.get()).exists) {
        await docRef.set({
          'name': fbUser.displayName ?? '',
          'email': fbUser.email ?? '',
          'created_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }

      await saveToken(token);
      await saveUser(user);
      await PushService.registerTokenForCurrentUser();
      await NotificationService.scheduleDailySymptomReminder();

      return {'access_token': token, 'token_type': 'bearer', 'user': user};
    } on FirebaseAuthException catch (e) {
      throw Exception(_authMessage(e));
    }
  }

  /// Change the signed-in user's password. Reauthenticates with the current
  /// password first (Firebase requires recent login for sensitive changes).
  static Future<void> changePassword(
      String currentPassword, String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not signed in');
    final email = user.email;
    if (email == null) {
      throw Exception('This account has no password to change.');
    }
    try {
      final cred =
          EmailAuthProvider.credential(email: email, password: currentPassword);
      await user.reauthenticateWithCredential(cred);
      await user.updatePassword(newPassword);
    } on FirebaseAuthException catch (e) {
      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          throw Exception('Current password is incorrect');
        case 'weak-password':
          throw Exception('New password is too weak (min 6 characters)');
        case 'requires-recent-login':
          throw Exception(
              'For security, please sign out and sign in again, then retry.');
        default:
          throw Exception(_authMessage(e));
      }
    }
  }

  /// Reauthenticate the current user with their password (needed before
  /// sensitive ops like account deletion when the login is no longer recent).
  static Future<void> reauthenticate(String password) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not signed in');
    final email = user.email;
    if (email == null) throw Exception('No email on this account');
    try {
      final cred =
          EmailAuthProvider.credential(email: email, password: password);
      await user.reauthenticateWithCredential(cred);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
        throw Exception('Incorrect password');
      }
      throw Exception(_authMessage(e));
    }
  }

  /// Permanently delete the user: Firestore data (user doc + scans/symptoms/
  /// notifications subcollections) first, then the Firebase Auth account.
  /// Throws Exception('requires-recent-login') if reauth is needed — the caller
  /// should prompt for the password, call [reauthenticate], then retry.
  static Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not signed in');

    // Subcollections must be deleted explicitly (deleting a doc doesn't cascade).
    await _deleteCollection(_scans());
    await _deleteCollection(_symptoms());
    await _deleteCollection(_notifs());
    await _userDoc().delete();

    try {
      await user.delete();
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        throw Exception('requires-recent-login');
      }
      throw Exception(_authMessage(e));
    }
  }

  static Future<void> _deleteCollection(
      CollectionReference<Map<String, dynamic>> col) async {
    final snap = await col.get();
    if (snap.docs.isEmpty) return;
    final batch = _fs.batch();
    for (final d in snap.docs) {
      batch.delete(d.reference);
    }
    await batch.commit();
  }

  static String _authMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Invalid email or password';
      case 'email-already-in-use':
        return 'Email already registered';
      case 'weak-password':
        return 'Password is too weak (min 6 characters)';
      case 'invalid-email':
        return 'Invalid email address';
      default:
        return e.message ?? 'Authentication failed';
    }
  }

  // ── Password reset — OTP flow stays on the backend ──────────────────────────
  /// Step 1 — Send OTP to the user's email
  static Future<void> forgotPassword(String email) async {
    final r = await http
        .post(
          Uri.parse('$backendBaseUrl/api/auth/forgot-password'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email}),
        )
        .timeout(_timeout);
    _parse(r);
  }

  /// Step 2 — Verify OTP, returns reset_token
  static Future<String> verifyOtp(String email, String otp) async {
    final r = await http
        .post(
          Uri.parse('$backendBaseUrl/api/auth/verify-otp'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'otp': otp}),
        )
        .timeout(_timeout);
    final data = _parse(r);
    return data['reset_token'] as String;
  }

  /// Step 3 — Set new password using reset_token
  static Future<void> resetPassword(
      String resetToken, String newPassword) async {
    final r = await http
        .post(
          Uri.parse('$backendBaseUrl/api/auth/reset-password'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(
              {'reset_token': resetToken, 'new_password': newPassword}),
        )
        .timeout(_timeout);
    _parse(r);
  }

  // ── Signup email verification — code sent via the backend ───────────────────
  /// Send a 6-digit verification code to [email] before account creation.
  static Future<void> sendEmailVerificationCode(String email) async {
    final r = await http
        .post(
          Uri.parse('$backendBaseUrl/api/auth/send-verification-code'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email}),
        )
        .timeout(_timeout);
    _parse(r);
  }

  /// Verify the code sent by [sendEmailVerificationCode]. Throws on bad code.
  static Future<void> verifyEmailCode(String email, String code) async {
    final r = await http
        .post(
          Uri.parse('$backendBaseUrl/api/auth/verify-email-code'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email, 'code': code}),
        )
        .timeout(_timeout);
    _parse(r);
  }

  // ── Dashboard (aggregated client-side from Firestore) ───────────────────────
  static Future<Map<String, dynamic>> getDashboard() async {
    final userSnap = await _userDoc().get();
    final u = userSnap.data() ?? {};
    final med = (u['medical_history'] as Map?) ?? {};

    Map<String, dynamic> scanEntry(
        QueryDocumentSnapshot<Map<String, dynamic>> d) {
      final m = d.data();
      return {
        'id': d.id,
        'scan_date': _ts(m['scan_date']),
        'risk_level': m['risk_level'] ?? 'Unknown',
        'ml_result': m['ml_result'],
        'diagnosis_label': m['diagnosis_label'] ?? '',
        'image_name': m['image_name'] ?? '',
        'image_url': m['image_url'] ?? '',
        'image_base64': m['image_base64'] ?? '',
      };
    }

    // Scans — the critical section. Isolated so a failure in the notifications
    // or symptoms queries below can never blank out the recent-scans list.
    List<Map<String, dynamic>> recentScans = [];
    Map<String, dynamic>? latestScan;
    int totalScans = 0;
    try {
      final scanSnap =
          await _scans().orderBy('scan_date', descending: true).get();
      final scanDocs = scanSnap.docs;
      totalScans = scanDocs.length;
      recentScans = scanDocs.take(3).map(scanEntry).toList();
      latestScan = scanDocs.isNotEmpty ? scanEntry(scanDocs.first) : null;
    } catch (e) {
      if (kDebugMode) debugPrint('Dashboard scans query failed: $e');
    }

    int unread = 0;
    try {
      unread =
          (await _notifs().where('read', isEqualTo: false).get()).docs.length;
    } catch (e) {
      if (kDebugMode) debugPrint('Dashboard notifications query failed: $e');
    }

    Map<String, dynamic>? symptomSummary;
    try {
      final symSnap = await _symptoms()
          .orderBy('checked_at', descending: true)
          .limit(1)
          .get();
      if (symSnap.docs.isNotEmpty) {
        final s = symSnap.docs.first.data();
        symptomSummary = {
          'severity': s['severity'] ?? '',
          'symptoms_count': (s['symptoms'] as List?)?.length ?? 0,
          'checked_at': _ts(s['checked_at']),
        };
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Dashboard symptoms query failed: $e');
    }

    return {
      'user': {
        'name': u['name'] ?? '',
        'email': u['email'] ?? '',
        'blood_type': u['blood_type'] ?? '',
        'gender': u['gender'] ?? '',
        'photo_url': u['photo_url'] ?? '',
        'photo_base64': u['photo_base64'] ?? '',
      },
      'stats': {
        'total_scans': totalScans,
        'unread_notifications': unread,
        'latest_scan': latestScan,
      },
      'recent_scans': recentScans,
      'latest_symptom': symptomSummary,
      'medical_summary': {
        'conditions_count': (med['conditions'] as List?)?.length ?? 0,
        'medications_count': (med['medications'] as List?)?.length ?? 0,
        'diabetes_type': med['diabetes_type'] ?? '',
      },
    };
  }

  // ── Profile ─────────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getProfile() async {
    final snap = await _userDoc().get();
    final u = snap.data() ?? {};
    return {
      'id': _uid(),
      'name': u['name'] ?? '',
      'email': u['email'] ?? '',
      'created_at': _ts(u['created_at']),
      'age': u['age'] ?? '',
      'gender': u['gender'] ?? '',
      'phone': u['phone'] ?? '',
      'address': u['address'] ?? '',
      'emergency_contact_name': u['emergency_contact_name'] ?? '',
      'emergency_contact_phone': u['emergency_contact_phone'] ?? '',
      'blood_type': u['blood_type'] ?? '',
      'photo_url': u['photo_url'] ?? '',
      'photo_base64': u['photo_base64'] ?? '',
    };
  }

  // ── Profile completion ──────────────────────────────────────────────────────
  /// Single source of truth for which fields count toward a "complete" profile.
  /// label → reads its value from the combined profile + medical maps.
  static final List<MapEntry<String, String Function(Map, Map)>>
      _completionFields = [
    MapEntry('Age', (p, m) => (p['age'] ?? '').toString()),
    MapEntry('Gender', (p, m) => (p['gender'] ?? '').toString()),
    MapEntry('Phone', (p, m) => (p['phone'] ?? '').toString()),
    MapEntry('Blood type', (p, m) => (p['blood_type'] ?? '').toString()),
    MapEntry('Diabetes type', (p, m) => (m['diabetes_type'] ?? '').toString()),
  ];

  /// Which edit screen owns each field — used to route the "Complete now" CTA
  /// to the right place. 'personal' → PersonalInfoScreen, 'medical' →
  /// MedicalHistoryScreen. Kept next to [_completionFields] on purpose.
  static const Map<String, String> _fieldScreen = {
    'Age': 'personal',
    'Gender': 'personal',
    'Phone': 'personal',
    'Blood type': 'personal',
    'Address': 'personal',
    'Emergency contact': 'personal',
    'Diabetes type': 'medical',
    'Diagnosis year': 'medical',
  };

  static String screenForField(String label) =>
      _fieldScreen[label] ?? 'personal';

  /// Returns `{ percent, missing (labels), isComplete, total, completed }`.
  static Future<Map<String, dynamic>> getProfileCompletion() async {
    final profile = await getProfile();
    final med = await getMedicalHistory();
    final missing = <String>[];
    for (final f in _completionFields) {
      if (f.value(profile, med).trim().isEmpty) missing.add(f.key);
    }
    final total = _completionFields.length;
    final completed = total - missing.length;
    return {
      'percent': total == 0 ? 100 : ((completed / total) * 100).round(),
      'missing': missing,
      'isComplete': missing.isEmpty,
      'total': total,
      'completed': completed,
      // Edit screen that owns the first missing field ('personal'|'medical').
      'firstTarget': missing.isEmpty ? null : screenForField(missing.first),
    };
  }

  // ── First-run onboarding flag (local) ───────────────────────────────────────
  static Future<bool> isOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('onboarding_seen') ?? false;
  }

  static Future<void> setOnboardingSeen() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('onboarding_seen', true);
  }

  // ── Images stored as base64 in Firestore (free Spark plan — no Storage) ─────
  /// Decode, resize (longest side ≤ [maxDim]) and JPEG-compress an image, then
  /// return a base64 string. Kept small so it stays well under Firestore's 1MB
  /// document limit.
  static Future<String> _encodeImage(XFile file,
      {int maxDim = 256, int quality = 60}) async {
    final raw = await file.readAsBytes();
    final decoded = img.decodeImage(raw);
    if (decoded == null) throw Exception('Could not read the selected image');
    final resized = (decoded.width > maxDim || decoded.height > maxDim)
        ? img.copyResize(
            decoded,
            width: decoded.width >= decoded.height ? maxDim : null,
            height: decoded.height > decoded.width ? maxDim : null,
          )
        : decoded;
    return base64Encode(img.encodeJpg(resized, quality: quality));
  }

  /// Save a profile photo as a compressed base64 thumbnail on users/{uid}
  /// (photo_base64). Returns the base64 string.
  static Future<String> uploadProfilePhoto(XFile image) async {
    final b64 = await _encodeImage(image, maxDim: 256, quality: 60);
    await _userDoc().set({'photo_base64': b64}, SetOptions(merge: true));
    await _notify(
      type: 'profile',
      title: 'Profile photo updated',
      message: 'Your new profile photo has been saved.',
    );
    return b64;
  }

  static Future<Map<String, dynamic>> updateProfile(
      Map<String, dynamic> data) async {
    final clean = {...data}..removeWhere((_, v) => v == null);
    clean['updated_at'] = FieldValue.serverTimestamp();
    await _userDoc().set(clean, SetOptions(merge: true));
    // Keep Firebase Auth display name in sync.
    if (clean['name'] is String) {
      await _auth.currentUser?.updateDisplayName(clean['name'] as String);
    }
    await _notify(
      type: 'profile',
      title: 'Records updated',
      message: 'Your profile was updated.',
    );
    return {'message': 'Profile updated successfully'};
  }

  // ── Medical History (stored as a map on the user doc) ───────────────────────
  static Future<Map<String, dynamic>> getMedicalHistory() async {
    final snap = await _userDoc().get();
    final med = (snap.data()?['medical_history'] as Map?) ?? {};
    return {
      'user_id': _uid(),
      'conditions': List<String>.from(med['conditions'] ?? []),
      'medications': List<String>.from(med['medications'] ?? []),
      'allergies': List<String>.from(med['allergies'] ?? []),
      'past_diagnoses': List<String>.from(med['past_diagnoses'] ?? []),
      'doctor_notes': med['doctor_notes'] ?? '',
      'diabetes_type': med['diabetes_type'] ?? '',
      'diagnosis_year': med['diagnosis_year'] ?? '',
    };
  }

  static Future<Map<String, dynamic>> updateMedicalHistory(
      Map<String, dynamic> data) async {
    final clean = {...data}..removeWhere((_, v) => v == null);
    final nested = <String, dynamic>{};
    clean.forEach((k, v) => nested['medical_history.$k'] = v);
    nested['medical_history.updated_at'] = FieldValue.serverTimestamp();
    await _userDoc().set({'medical_history': {}}, SetOptions(merge: true));
    await _userDoc().update(nested);
    await _notify(
      type: 'medical',
      title: 'Records updated',
      message: 'Your medical history was updated.',
    );
    return {'message': 'Medical history updated'};
  }

  // ── Retinal Scans ────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getScans() async {
    final snap =
        await _scans().orderBy('scan_date', descending: true).limit(50).get();
    final scans = snap.docs.map((d) {
      final m = d.data();
      return {
        'id': d.id,
        '_id': d.id,
        'user_id': _uid(),
        'scan_date': _ts(m['scan_date']),
        'ml_result': m['ml_result'],
        'risk_level': m['risk_level'] ?? 'Unknown',
        'diagnosis_label': m['diagnosis_label'] ?? '',
        'doctor_comments': m['doctor_comments'] ?? '',
        'image_name': m['image_name'] ?? '',
        'image_url': m['image_url'] ?? '',
        'image_base64': m['image_base64'] ?? '',
      };
    }).toList();
    return {'scans': scans, 'total': scans.length};
  }

  static Future<Map<String, dynamic>> saveScan(
      Map<String, dynamic> data, {XFile? image}) async {
    final ml = (data['ml_result'] as Map?) ?? {};

    // Persist the scan image to Storage so it can be shown in history later.
    String imageB64 = (data['image_base64'] as String?) ?? '';
    if (image != null) {
      try {
        // Slightly larger than the avatar so the scan stays legible in detail.
        imageB64 = await _encodeImage(image, maxDim: 400, quality: 55);
      } catch (e) {
        // Non-fatal — keep the scan even if image encoding fails.
        if (kDebugMode) debugPrint('Scan image encode failed: $e');
      }
    }

    final doc = {
      'scan_date': FieldValue.serverTimestamp(),
      'ml_result': ml,
      'risk_level': data['risk_level'] ?? 'Low',
      'diagnosis_label': ml['prediction'] ?? '',
      'doctor_comments': data['doctor_comments'] ?? '',
      'image_name': data['image_name'] ?? '',
      'image_base64': imageB64,
    };
    final ref = await _scans().add(doc);
    await _notify(
      type: 'scan',
      title: 'Scan complete',
      message: 'Your retinal analysis is ready.',
    );
    return {'message': 'Scan saved', 'scan_id': ref.id};
  }

  /// Upload retinal image and get AI prediction (FastAPI / TensorFlow).
  static Future<Map<String, dynamic>> predict(XFile imageFile) async {
    final token = await getToken();
    final req = http.MultipartRequest(
      'POST',
      Uri.parse('$backendBaseUrl/api/predict'),
    );
    if (token != null) req.headers['Authorization'] = 'Bearer $token';

    if (kIsWeb) {
      final bytes = await imageFile.readAsBytes();
      req.files.add(http.MultipartFile.fromBytes(
        'file',
        bytes,
        filename: imageFile.name,
        contentType: MediaType('image', 'jpeg'),
      ));
    } else {
      req.files.add(await http.MultipartFile.fromPath(
        'file',
        imageFile.path,
        contentType: MediaType('image', 'jpeg'),
      ));
    }

    // Allow extra time for the free host to cold-start (wake from sleep).
    final streamed = await req.send().timeout(const Duration(seconds: 120));
    final resp = await http.Response.fromStream(streamed);
    return _parse(resp);
  }

  // ── Symptoms ──────────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getSymptoms() async {
    final snap = await _symptoms()
        .orderBy('checked_at', descending: true)
        .limit(100)
        .get();
    final results = snap.docs.map((d) {
      final m = d.data();
      return {
        'id': d.id,
        '_id': d.id,
        'checker_name': m['checker_name'] ?? 'Diabetic Symptom Check',
        'symptoms': List<String>.from(m['symptoms'] ?? []),
        'severity': m['severity'] ?? '',
        'recommendations': m['recommendations'] ?? '',
        'possible_conditions':
            List<String>.from(m['possible_conditions'] ?? []),
        'checked_at': _ts(m['checked_at']),
      };
    }).toList();
    return {'results': results, 'total': results.length};
  }

  static Future<Map<String, dynamic>> saveSymptom(
      Map<String, dynamic> data) async {
    final symptoms = List<String>.from(data['symptoms'] ?? []);
    final severity = data['severity'] ?? '';
    final ref = await _symptoms().add({
      'checker_name': data['checker_name'] ?? 'Diabetic Symptom Check',
      'symptoms': symptoms,
      'severity': severity,
      'recommendations': data['notes'] ?? data['recommendations'] ?? '',
      'possible_conditions':
          List<String>.from(data['possible_conditions'] ?? []),
      'checked_at': FieldValue.serverTimestamp(),
    });

    // Mirror old behaviour: auto-create a notification.
    await _notifs().add({
      'type': 'symptom_alert',
      'title': 'Symptom Check Completed',
      'message': 'Severity: $severity. ${symptoms.length} symptom(s) logged.',
      'read': false,
      'created_at': FieldValue.serverTimestamp(),
    });

    await NotificationService.show(
      title: 'Symptom check saved',
      body: 'Severity: $severity. ${symptoms.length} symptom(s) logged.',
    );

    return {'message': 'Symptom entry saved', 'id': ref.id};
  }

  // ── Notifications ─────────────────────────────────────────────────────────────
  static Future<Map<String, dynamic>> getNotifications() async {
    final snap =
        await _notifs().orderBy('created_at', descending: true).limit(50).get();
    final items = snap.docs.map((d) {
      final m = d.data();
      return {
        'id': d.id,
        '_id': d.id,
        'type': m['type'] ?? '',
        'title': m['title'] ?? '',
        'message': m['message'] ?? '',
        'read': m['read'] ?? false,
        'created_at': _ts(m['created_at']),
      };
    }).toList();
    final unread = items.where((n) => n['read'] == false).length;
    return {'notifications': items, 'unread_count': unread};
  }

  static Future<void> markNotificationRead(String id) async {
    await _notifs().doc(id).update({'read': true});
  }

  static Future<void> markAllNotificationsRead() async {
    final snap = await _notifs().where('read', isEqualTo: false).get();
    final batch = _fs.batch();
    for (final d in snap.docs) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();
  }
}
