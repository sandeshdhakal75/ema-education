import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'register_page.dart';
import 'user_home_page.dart';
import 'admin_dashboard_page.dart';
import 'forgot_password_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _obscurePassword = true;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedCredentials();
  }

  Future<void> _loadSavedCredentials() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedEmail = prefs.getString('email');
    if (savedEmail != null) {
      setState(() {
        _emailController.text = savedEmail;
      });
    }
  }


  // Clear all session data
  Future<void> _clearSession() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear(); // Clear all stored data
    // Or selectively clear specific keys:
    // await prefs.remove('email');
    // await prefs.remove('user_token');
    // await prefs.remove('user_role');
    // await prefs.remove('user_name');
    // await prefs.remove('user_id');
  }

  Future<void> _login() async {
    if (_formKey.currentState?.validate() ?? false) {
      setState(() {
        _isLoading = true;
      });

      final String email = _emailController.text.trim();
      final String password = _passwordController.text;

      if (password.isEmpty) {
        setState(() {
          _isLoading = false;
        });
        _showRetrySnackBar();
        return;
      }

      // Clear any existing session before login
      await _clearSession();

      final Uri url = Uri.parse("https://theemaeducation.com/login.php");

      try {
        final response = await http
            .post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: json.encode({
            'email': email,
            'password': password,
          }),
        )
            .timeout(const Duration(seconds: 10), onTimeout: () {
          setState(() {
            _isLoading = false;
          });
          _showRetrySnackBar();
          return http.Response('Timeout', 408);
        });

        setState(() {
          _isLoading = false;
        });

        if (response.statusCode == 200 && response.body.isNotEmpty) {
          if (response.headers['content-type']?.contains('application/json') ??
              false) {
            final Map<String, dynamic> responseData =
                json.decode(response.body);

            if (responseData['success']) {
              // Save login session data
              await _saveLoginSession(email, responseData);
              
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text(
                        "Login successful, Welcome ${responseData['name']}!")),
              );

              String fullName = responseData['name'] ?? 'Unknown User';
              String profileImage = responseData['image'] ?? '';
              bool isAdmin = responseData['role'] == 'admin';

              if (isAdmin) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AdminDashboardPage(
                      fullName: fullName,
                      profileImage: profileImage,
                      isAdmin: isAdmin,
                      userEmail: email,
                    ),
                  ),
                );
              } else {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (context) => UserHomePage(
                      fullName: fullName,
                      profileImage: profileImage,
                      isAdmin: isAdmin,
                      userEmail: email,
                      userIdentifier: '',
                      folderId: null,
                      folderName: '',
                    ),
                  ),
                );
              }
            } else {
              _showRetrySnackBar();
            }
          } else {
            _showRetrySnackBar();
          }
        } else {
          _showRetrySnackBar();
        }
      } catch (e) {
        setState(() {
          _isLoading = false;
        });
        _showRetrySnackBar();
      }
    }
  }

  // Save complete login session
  Future<void> _saveLoginSession(String email, Map<String, dynamic> userData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('email', email);
    await prefs.setString('user_name', userData['name'] ?? '');
    await prefs.setString('user_role', userData['role'] ?? '');
    await prefs.setString('user_image', userData['image'] ?? '');
    await prefs.setString('user_id', userData['user_id']?.toString() ?? '');
    await prefs.setBool('is_logged_in', true);
    await prefs.setInt('login_timestamp', DateTime.now().millisecondsSinceEpoch);
    
    // If your backend provides a session token, save it
    if (userData['session_token'] != null) {
      await prefs.setString('session_token', userData['session_token']);
    }
  }

  // Logout method to clear session and redirect

  // Call backend logout endpoint

  // Clear local session data

  // Check if user is already logged in

  // Get current user data from session

  void _showRetrySnackBar() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text("Failed to login. Please try again."),
        action: SnackBarAction(
          label: 'Retry',
          onPressed: _login,
        ),
      ),
    );
  }

  void _togglePasswordVisibility() {
    setState(() {
      _obscurePassword = !_obscurePassword;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: const Text("Login"),
          backgroundColor: Colors.teal,
          elevation: 4,
          centerTitle: true,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints:
                    BoxConstraints(maxWidth: MediaQuery.of(context).size.width),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      "Login to Your Account",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.teal,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _emailController,
                            keyboardType: TextInputType.emailAddress,
                            enabled: !_isLoading,
                            decoration: InputDecoration(
                              labelText: "Email",
                              prefixIcon: const Icon(Icons.email),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              filled: true,
                              fillColor: Colors.grey[100],
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your email';
                              }
                              String pattern =
                                  r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$';
                              RegExp regex = RegExp(pattern);
                              if (!regex.hasMatch(value)) {
                                return 'Enter a valid email address';
                              }
                              return null;
                            },
                            style: const TextStyle(
                                overflow: TextOverflow.ellipsis),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            enabled: !_isLoading,
                            decoration: InputDecoration(
                              labelText: "Password",
                              prefixIcon: const Icon(Icons.lock),
                              suffixIcon: IconButton(
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                                onPressed: _togglePasswordVisibility,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              filled: true,
                              fillColor: Colors.grey[100],
                            ),
                            validator: (value) {
                              if (value == null || value.isEmpty) {
                                return 'Please enter your password';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 24),
                          ElevatedButton(
                            onPressed: _isLoading ? null : _login,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(double.infinity, 48),
                              backgroundColor: Colors.teal,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              elevation: 2,
                            ),
                            child: _isLoading
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                          Colors.white),
                                    ),
                                  )
                                : const Text(
                                    'Login',
                                    style: TextStyle(fontSize: 16),
                                  ),
                          ),
                          const SizedBox(height: 12),
                          TextButton(
                            onPressed: _isLoading ? null : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) =>
                                        const ForgotPasswordPage()),
                              );
                            },
                            child: const Text(
                              "Forgot Password?",
                              style:
                                  TextStyle(color: Colors.teal, fontSize: 14),
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _isLoading ? null : () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (context) => const RegisterPage()),
                              );
                            },
                            child: const Text(
                              "Don't have an account? Register here",
                              style:
                                  TextStyle(color: Colors.teal, fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ));
  }
}