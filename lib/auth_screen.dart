import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class AuthScreen extends StatefulWidget {
  const AuthScreen({Key? key}) : super(key: key);

  @override
  _AuthScreenState createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  String _verificationId = '';
  String _backendMessage = '';

  // Step 1: Send the verification code to the phone number
  Future<void> _verifyPhoneNumber() async {
    await _auth.verifyPhoneNumber(
      phoneNumber: _phoneController.text,
      verificationCompleted: (PhoneAuthCredential credential) async {
        // Auto-sign in on Android
        await _auth.signInWithCredential(credential);
        _sendTokenToBackend();
      },
      verificationFailed: (FirebaseAuthException e) {
        _showSnackBar('Verification failed: ${e.message}');
      },
      codeSent: (String verificationId, int? resendToken) {
        setState(() {
          _verificationId = verificationId;
        });
        _showSnackBar('Verification code sent.');
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        setState(() {
          _verificationId = verificationId;
        });
      },
    );
  }

  // Step 2: Sign in with the OTP
  Future<void> _signInWithOtp() async {
    final PhoneAuthCredential credential = PhoneAuthProvider.credential(
      verificationId: _verificationId,
      smsCode: _otpController.text,
    );
    try {
      await _auth.signInWithCredential(credential);
      _showSnackBar('Signed in successfully!');
      _sendTokenToBackend();
    } on FirebaseAuthException catch (e) {
      _showSnackBar('Invalid OTP: ${e.message}');
    }
  }

  // Step 3: Send the Firebase ID token to your FastAPI backend
  Future<void> _sendTokenToBackend() async {
    final user = _auth.currentUser;
    if (user == null) return;

    final idToken = await user.getIdToken();
    const String backendUrl = 'http://10.0.2.2:8000/verify_token'; // Android Emulator
    // For iOS Simulator: const String backendUrl = 'http://127.0.0.1:8000/verify_token';

    try {
      final response = await http.post(
        Uri.parse(backendUrl),
        headers: {'Authorization': 'Bearer $idToken'},
      );

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        setState(() {
          _backendMessage = 'Backend says: ${data['message']}';
        });
      } else {
        setState(() {
          _backendMessage = 'Backend error: ${response.body}';
        });
      }
    } catch (e) {
      setState(() {
        _backendMessage = 'Error connecting to backend: $e';
      });
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Phone Auth')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _phoneController,
              decoration: const InputDecoration(labelText: 'Phone Number (e.g., +14085551234)'),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _verifyPhoneNumber,
              child: const Text('Send Code'),
            ),
            const SizedBox(height: 32),
            TextField(
              controller: _otpController,
              decoration: const InputDecoration(labelText: 'Enter OTP'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _signInWithOtp,
              child: const Text('Sign In'),
            ),
            const SizedBox(height: 32),
            Text(_backendMessage, style: const TextStyle(color: Colors.red)),
          ],
        ),
      ),
    );
  }
}