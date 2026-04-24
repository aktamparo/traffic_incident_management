import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/design_system.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _supabase = Supabase.instance.client;
  bool _isLoading = false;
  String? _errorMessage;
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    // Listen for auth state changes (for OAuth redirect only - Email login is handled in _loginWithEmail)
    _supabase.auth.onAuthStateChange.listen((data) async {
      if (data.event == AuthChangeEvent.signedIn && data.session?.user != null) {
        final userId = data.session!.user.id;

        // Create or get user account
        try {
          final existing = await _supabase
              .from('accounts')
              .select('role')
              .eq('auth_user_id', userId)
              .maybeSingle();
          
          // If first time login, create account record
          if (existing == null) {
            await _supabase.from('accounts').insert({
              'auth_user_id': userId,
              'role': 'ADMIN', // Set default role or adjust as needed
            });
          }
          
          // Check if user is admin
          final isAdmin = await _isUserAdmin(userId);
          if (!isAdmin) {
            if (mounted) {
              setState(() {
                _errorMessage = 'Access denied. Only admin users can log in.';
              });
            }
            await _supabase.auth.signOut();
            return;
          }
          
          if (mounted) {
            Navigator.of(context).pushReplacementNamed('/dashboard');
          }
        } catch (e) {
          if (mounted) {
            setState(() {
              _errorMessage = 'Failed to create user account: $e';
            });
          }
          await _supabase.auth.signOut();
        }
      }
    });
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _loginWithEmail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final response = await _supabase.auth.signInWithPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );

      if (!mounted) return;

      final userId = response.user?.id;
      if (userId == null) {
        setState(() {
          _errorMessage = 'Login failed: No user ID';
        });
        return;
      }

      // Create or get user account
      try {
        final existing = await _supabase
            .from('accounts')
            .select('role')
            .eq('auth_user_id', userId)
            .maybeSingle();
        
        // If first time login, create account record
        if (existing == null) {
          await _supabase.from('accounts').insert({
            'auth_user_id': userId,
            'role': 'ADMIN',
          });
        }
        
        // Check if user is admin
        final isAdmin = await _isUserAdmin(userId);
        if (!isAdmin) {
          if (mounted) {
            setState(() {
              _errorMessage = 'Access denied. Only admin users can log in.';
            });
          }
          await _supabase.auth.signOut();
          return;
        }
        
        if (mounted) {
          Navigator.of(context).pushReplacementNamed('/dashboard');
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _errorMessage = 'Failed to create user account: $e';
          });
        }
        await _supabase.auth.signOut();
      }
    } on AuthException catch (e) {
      setState(() {
        _errorMessage = e.message;
      });
    } catch (e) {
      setState(() {
        _errorMessage = 'An error occurred: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loginWithGoogle() async {
    try {
      await _supabase.auth.signInWithOAuth(OAuthProvider.google);
      // Auth state listener will handle checking admin status
    } on AuthException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Auth error: ${e.message}';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Google Sign-In error: $e';
        });
      }
    }
  }

  Future<bool> _isUserAdmin(String userId) async {
    try {
      final response = await _supabase
          .from('accounts')
          .select('role')
          .eq('auth_user_id', userId)
          .maybeSingle();

      return response != null && response['role'] == 'ADMIN';
    } catch (e) {
      throw Exception('Failed to check admin status: $e');
    }
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: BanDashiColors.textPrimary, size: 20),
        const SizedBox(width: 16),
        Text(
          text,
          style: TextStyle(
            color: BanDashiColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWeb = MediaQuery.of(context).size.width > 768;
    
    return Scaffold(
      backgroundColor: Colors.white,
      body: isWeb ? _buildWebLayout(context) : _buildMobileLayout(context),
    );
  }

  Widget _buildWebLayout(BuildContext context) {
    return Row(
      children: [
        // Left Panel - Dark Branding
        Expanded(
          child: Container(
            color: const Color.fromARGB(255, 255, 255, 255),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(48.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.black, width: 1),
                          ),
                          child: _buildContactRow(Icons.lock, 'Admin Only Access'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 32),
                    Text(
                      'Traffic Incident',
                      style: TextStyle(
                        fontSize: 72,
                        fontWeight: FontWeight.w900,
                        color: const Color.fromARGB(255, 0, 0, 0),
                      ),
                    ),
                    Text(
                      'Management',
                      style: TextStyle(
                        fontSize: 72,
                        fontWeight: FontWeight.w900,
                        color: const Color.fromARGB(255, 0, 0, 0),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Welcome! Please sign in to your account.',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.black.withOpacity(0.7),
                        height: 1.5,
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Right Panel - Yellow Form Card
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(48.0),
            child: Center(
              child: _buildLoginForm(context),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMobileLayout(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            const SizedBox(height: 48),
            _buildLoginForm(context),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  Widget _buildContactRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, color: BanDashiColors.yellow, size: 20),
        const SizedBox(width: 16),
        Text(
          text,
          style: const TextStyle(
            color: Colors.black,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    final isWeb = MediaQuery.of(context).size.width > 768;
    final formWidth = isWeb ? 480.0 : double.infinity;
    
    return Container(
      width: formWidth,
      constraints: BoxConstraints(
        minHeight: 500,
      ),
      padding: const EdgeInsets.all(40.0),
      decoration: BoxDecoration(
        color: BanDashiColors.yellow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFB0B0B0), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
          // Email Field
          Text(
            'Email',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
            ),
            child: TextField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                hintText: 'name@example.com',
                hintStyle: TextStyle(
                  color: Colors.black.withOpacity(0.5),
                  fontSize: 12,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                border: InputBorder.none,
              ),
              enabled: !_isLoading,
            ),
          ),
          const SizedBox(height: 24),
          // Password Field
          Text(
            'Password',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.black,
            ),
          ),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              color: Colors.white,
              border: Border.all(color: const Color(0xFFE8E8E8), width: 1),
            ),
            child: TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              decoration: InputDecoration(
                hintText: 'Enter your password',
                hintStyle: TextStyle(
                  color: Colors.black.withOpacity(0.5),
                  fontSize: 12,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                border: InputBorder.none,
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    color: Colors.black.withOpacity(0.6),
                    size: 18,
                  ),
                  onPressed: () {
                    setState(() {
                      _obscurePassword = !_obscurePassword;
                    });
                  },
                ),
              ),
              enabled: !_isLoading,
            ),
          ),
          const SizedBox(height: 32),
          // Sign In Button
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              onPressed: _isLoading ? null : _loginWithEmail,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.black,
                disabledBackgroundColor: Colors.grey,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: _isLoading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text(
                      'Sign In',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 24),
          // Google Sign In
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton(
              onPressed: _isLoading ? null : _loginWithGoogle,
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.black,
                side: const BorderSide(color: Colors.black, width: 1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'images/google_logo.png',
                    height: 18,
                    width: 18,
                  ),
                  const SizedBox(width: 8),
                  const Text('Sign in with Google'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          if (_errorMessage != null) const SizedBox(height: 20),
          // Error Message
          if (_errorMessage != null)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade400, size: 16),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: Colors.red.shade700,
                        fontSize: 12,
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
}

