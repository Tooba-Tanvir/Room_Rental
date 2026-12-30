// register_screen.dart
import 'dart:async';
import 'package:flutter/material.dart'; //ui components
import 'package:flutter/services.dart'; //flutter services
import 'package:firebase_auth/firebase_auth.dart'; //firebase authentication
import 'package:cloud_firestore/cloud_firestore.dart'; //firestore

//parent class
class RegisterScreen extends StatefulWidget {
  const RegisterScreen({Key? key}) : super(key: key);

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState(); //calling child class
}

//child class
class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  // Controllers
  //For Input
  final _emailController = TextEditingController(); //email
  final _cnicController = TextEditingController(); //cnic
  final _dobController = TextEditingController(); // date of birth
  final _contactController = TextEditingController(); //cntact number
  final _passwordController = TextEditingController(); //password
  final _confirmPasswordController = TextEditingController(); //confrm pass

  // State
  bool _obscurePassword = true; //hide password
  bool _obscureConfirmPassword = true; //hide confirm password
  bool _isLoading = false;
  bool _isCheckingEmail = false;
  String? _selectedCategory;
  String? _selectedGender;
  int? _calculatedAge;
//category
  final List<String> _categories = ['Tenant', 'Landlord', 'Admin'];

  @override
  //delete
  void dispose() {
    _emailController.dispose();
    _cnicController.dispose();
    _dobController.dispose();
    _contactController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  //validity checks
  // email
  Future<bool> _isEmailValid(String email) async {
    //format
    final formatOk = RegExp(
      r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$',
    ).hasMatch(email.trim());

    if (!formatOk) return false;

    // fake domain block
    final blockedDomains = [
      'mailinator.com',
      'guerrillamail.com',
      'tempmail.com',
      'throwaway.email',
      'fakeinbox.com',
      'sharklasers.com',
      'yopmail.com',
      'gmail.co',
      'gnail.co',
    ];
    final domain = email.split('@').last.toLowerCase();
    if (blockedDomains.contains(domain)) return false;

    return true;
  }

  //  Calculate age
  int _calculateAge(DateTime birthDate) {
    final today = DateTime.now();
    int age = today.year - birthDate.year;
    if (today.month < birthDate.month ||
        (today.month == birthDate.month && today.day < birthDate.day)) {
      age--;
    }
    return age;
  }

  //  Format CNIC: XXXXX-XXXXXXX-X
  String _formatCnic(String digits) {
    if (digits.length <= 5) return digits;
    if (digits.length <= 12) {
      return '${digits.substring(0, 5)}-${digits.substring(5)}';
    }
    return '${digits.substring(0, 5)}-${digits.substring(5, 12)}-${digits.substring(12)}';
  }

  // ── Format Contact: 03XX-XXXXXXX ──
  String _formatContact(String value) {
    value = value.replaceAll('-', '');
    if (value.length > 4) {
      value = '${value.substring(0, 4)}-${value.substring(4)}';
    }
    return value;
  }

  // ── Show SnackBar ──
  void _showSnackBar(String message, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  // ══════════════════════════════
  //  VERIFICATION POPUP
  // ══════════════════════════════
  void _showVerificationPopup(String email) {
    Timer? autoCheckTimer;
    bool canResend = true;
    bool isResending = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            // Auto check: har 3 second mein verify check karo
            autoCheckTimer ??= Timer.periodic(const Duration(seconds: 3), (
              _,
            ) async {
              await FirebaseAuth.instance.currentUser?.reload();
              final user = FirebaseAuth.instance.currentUser;
              if (user?.emailVerified == true) {
                autoCheckTimer?.cancel();
                if (ctx.mounted) {
                  Navigator.of(ctx).pop();
                  if (mounted) {
                    Navigator.of(context).pop();
                    _showSnackBar('Email verified! Welcome ', Colors.green);
                  }
                }
              }
            });

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ── Icon ──
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.mark_email_unread_outlined,
                        size: 52,
                        color: Colors.deepPurple.shade500,
                      ),
                    ),
                    const SizedBox(height: 18),

                    //  Title
                    const Text(
                      'Verify Your Account',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Email badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.deepPurple.shade50,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Colors.deepPurple.shade100),
                      ),
                      child: Text(
                        email,
                        style: TextStyle(
                          color: Colors.deepPurple.shade700,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    Text(
                      'A verification link has been sent to your email address. Please open your inbox or spam folder and click the link to activate your account.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13,
                        color: Colors.grey.shade600,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Auto checking indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 10,
                          height: 10,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.5,
                            color: Colors.deepPurple.shade300,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Waiting for verification...',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade400,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // ── I've Verified button ──
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          await FirebaseAuth.instance.currentUser?.reload();
                          final user = FirebaseAuth.instance.currentUser;
                          if (user?.emailVerified == true) {
                            autoCheckTimer?.cancel();
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              Navigator.of(context).pop();
                              _showSnackBar(
                                'Email verified! Welcome 🎉',
                                Colors.green,
                              );
                            }
                          } else {
                            _showSnackBar(
                              'Email not verified yet. Please check your inbox or spam folder.',
                              Colors.orange,
                            );
                          }
                        },
                        icon: const Icon(
                          Icons.check_circle_outline,
                          color: Colors.white,
                          size: 18,
                        ),
                        label: const Text(
                          "I've Verified My Email",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // ── Resend button ──
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: (canResend && !isResending)
                            ? () async {
                                setDialogState(() {
                                  canResend = false;
                                  isResending = true;
                                });
                                try {
                                  await FirebaseAuth.instance.currentUser
                                      ?.sendEmailVerification();
                                  _showSnackBar(
                                    'Verification email resent!',
                                    Colors.blue,
                                  );
                                } catch (_) {
                                  _showSnackBar(
                                    'Could not resend. Try again later.',
                                    Colors.red,
                                  );
                                }
                                setDialogState(() => isResending = false);
                                await Future.delayed(
                                  const Duration(seconds: 30),
                                );
                                if (ctx.mounted) {
                                  setDialogState(() => canResend = true);
                                }
                              }
                            : null,
                        icon: isResending
                            ? SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.5,
                                  color: Colors.deepPurple.shade300,
                                ),
                              )
                            : Icon(
                                Icons.send_outlined,
                                size: 16,
                                color:
                                    canResend ? Colors.deepPurple : Colors.grey,
                              ),
                        label: Text(
                          isResending
                              ? 'Sending...'
                              : canResend
                                  ? 'Resend Email'
                                  : 'Wait 30 seconds...',
                          style: TextStyle(
                            color: canResend ? Colors.deepPurple : Colors.grey,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: BorderSide(
                            color: canResend
                                ? Colors.deepPurple
                                : Colors.grey.shade300,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // ── Cancel ──
                    TextButton(
                      onPressed: () async {
                        autoCheckTimer?.cancel();
                        try {
                          await FirebaseAuth.instance.currentUser?.delete();
                        } catch (_) {}
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: Text(
                        'Cancel Registration',
                        style: TextStyle(
                          color: Colors.red.shade400,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ══════════════════════════════
  //  REGISTER METHOD
  // ══════════════════════════════
  Future<void> _registerUser() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedGender == null) {
      _showSnackBar('Please select your gender.', Colors.orange);
      return;
    }

    // ── Step 1: Email validity check ──
    setState(() => _isCheckingEmail = true);
    final emailValid = await _isEmailValid(_emailController.text.trim());
    setState(() => _isCheckingEmail = false);

    if (!emailValid) {
      _showSnackBar(
        'Please enter a correct and valid email address.',
        Colors.red,
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // ── Step 2: CNIC duplicate check ──
      final cnicCheck = await FirebaseFirestore.instance
          .collection('users')
          .where('cnic', isEqualTo: _cnicController.text.trim())
          .get();

      if (cnicCheck.docs.isNotEmpty) {
        _showSnackBar('This CNIC is already registered.', Colors.red);
        return; // <-- return here exits finally block still runs
      }

      // ── Step 3: Contact number duplicate check ──       ← NEW
      final contactCheck = await FirebaseFirestore.instance
          .collection('users')
          .where('contact', isEqualTo: _contactController.text.trim())
          .get();

      if (contactCheck.docs.isNotEmpty) {
        _showSnackBar(
          'This contact number is already registered.',
          Colors.red,
        );
        return;
      }

      // ── Step 4: Firebase Auth user create karo ──
      final userCredential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      final uid = userCredential.user!.uid;

      // ── Step 5: Firestore mein save karo ──
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'uid': uid,
        'email': _emailController.text.trim(),
        'cnic': _cnicController.text.trim(),
        'dob': _dobController.text.trim(),
        'age': _calculatedAge,
        'contact': _contactController.text.trim(),
        'category': _selectedCategory,
        'role': _selectedCategory?.toLowerCase() ?? 'tenant',
        'gender': _selectedGender,
        'isVerified': false,
        'isSuspended': false,
        'verificationStatus': 'not_submitted',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // ── Step 6: Verification email bhejo ──
      await userCredential.user!.sendEmailVerification();

      // ── Step 7: Popup dikhao ──
      if (mounted) {
        _showVerificationPopup(_emailController.text.trim());
      }
    } on FirebaseAuthException catch (e) {
      String message = 'Registration failed.';
      if (e.code == 'email-already-in-use') {
        message = 'This email is already registered.';
      } else if (e.code == 'weak-password') {
        message = 'Password is too weak.';
      } else if (e.code == 'invalid-email') {
        message = 'Please enter a correct and valid email address.';
      } else {
        message = e.message ?? 'Registration failed.';
      }
      _showSnackBar(message, Colors.red);
    } on FirebaseException catch (e) {
      _showSnackBar('Database error: ${e.message}', Colors.red);
    } catch (e) {
      _showSnackBar('Error: $e', Colors.red);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

//ui
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        title: const Text(
          'Create Account', //main title
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            children: [
              //  PURPLE HEADER

              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 30),
                color: Colors.deepPurple,
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_add_outlined,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Join Us Today',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Fill in the details to get started',
                          style: TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              //  FORM
              Padding(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Section: Account Info
                      const _SectionHeader(title: 'Account Information'),
                      const SizedBox(height: 12),

                      // Email
                      _buildField(
                        controller: _emailController,
                        label: 'Email Address', //above text field
                        hint: 'Enter your email', //inside text field
                        icon: Icons.email_outlined,
                        keyboardType: TextInputType.emailAddress,
                        //validation check
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Email is required'; //error
                          }
                          if (!RegExp(
                            r'^[a-zA-Z0-9._%+\-]+@[a-zA-Z0-9.\-]+\.[a-zA-Z]{2,}$', //syntax
                          ).hasMatch(val.trim())) {
                            return 'Please enter a correct and valid email address'; //error
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Password
                      _buildPasswordField(
                        controller: _passwordController, //input
                        label: 'Password', //above text field
                        hint: 'Minimum 6 characters', //inside text field
                        obscure: _obscurePassword, //hide ppassword
                        onToggle: () => setState(
                          () => _obscurePassword =
                              !_obscurePassword, //see password
                        ),
                        //validation
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            //empty
                            return 'Password is required'; //error
                          }
                          if (val.length < 6)
                            return 'Minimum 6 characters'; //min length
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Confirm Password
                      _buildPasswordField(
                        controller: _confirmPasswordController,
                        label: 'Confirm Password', //above text field
                        hint: 'Re-enter your password', //inside text field
                        obscure: _obscureConfirmPassword, //hide password
                        onToggle: () => setState(
                          //see password
                          () => _obscureConfirmPassword =
                              !_obscureConfirmPassword,
                        ),
                        //validation
                        validator: (val) {
                          if (val == null || val.isEmpty) {
                            return 'Please confirm password'; //if field is empty
                          }
                          if (val != _passwordController.text) {
                            return 'Passwords do not match'; //error
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Section: Personal Info
                      const _SectionHeader(title: 'Personal Information'),
                      const SizedBox(height: 12),

                      // CNIC
                      _buildField(
                        controller: _cnicController, //input
                        label: 'CNIC Number', //above text field
                        hint: 'XXXXX-XXXXXXX-X', //inside text field
                        icon: Icons.credit_card_outlined,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
                          LengthLimitingTextInputFormatter(15),
                        ],
                        //- add krna auto pe
                        onChanged: (val) {
                          final digits = val.replaceAll('-', '');
                          final formatted = _formatCnic(digits);
                          if (formatted != val) {
                            _cnicController.value = TextEditingValue(
                              text: formatted,
                              selection: TextSelection.collapsed(
                                offset: formatted.length,
                              ),
                            );
                          }
                        },
                        //validation
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            //if field is empty
                            return 'CNIC is required';
                          }
                          if (!RegExp(r'^\d{5}-\d{7}-\d{1}$').hasMatch(val)) {
                            return 'Format: XXXXX-XXXXXXX-X'; //error
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 14),

                      // Date of Birth
                      _buildField(
                        controller: _dobController,
                        label: 'Date of Birth',
                        hint: 'Tap to select date',
                        icon: Icons.cake_outlined,
                        readOnly: true,
                        onTap: () async {
                          //calendar
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: DateTime(2000),
                            firstDate: DateTime(1920),
                            lastDate: DateTime.now(),
                            builder: (context, child) => Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: const ColorScheme.light(
                                  primary: Colors.deepPurple,
                                  onPrimary: Colors.white,
                                ),
                              ),
                              child: child!,
                            ),
                          );
                          //calculate age
                          if (picked != null) {
                            setState(() {
                              _dobController.text =
                                  '${picked.day}/${picked.month}/${picked.year}';
                              _calculatedAge = _calculateAge(picked);
                            });
                          }
                        }, //error
                        validator: (val) => (val == null || val.isEmpty)
                            ? 'Date of birth is required'
                            : null,
                      ),

                      // Age display
                      if (_calculatedAge != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 6, left: 4),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.info_outline,
                                size: 14,
                                color: Colors.deepPurple,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Age: $_calculatedAge years',
                                style: const TextStyle(
                                  color: Colors.deepPurple,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),

                      const SizedBox(height: 14),

                      // Contact
                      _buildField(
                        controller: _contactController,
                        label: 'Contact Number', //heading of txt field
                        hint: '03XX-XXXXXXX', //inside text field
                        icon: Icons.phone_outlined,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(11),
                        ],
                        onChanged: (val) {
                          final formatted = _formatContact(val);
                          if (formatted != val) {
                            _contactController.value = TextEditingValue(
                              text: formatted,
                              selection: TextSelection.collapsed(
                                offset: formatted.length,
                              ),
                            );
                          }
                        }, //validation
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'Contact number is required';
                          }
                          if (!RegExp(r'^03\d{2}-\d{7}$').hasMatch(val)) {
                            return 'Format: 03XX-XXXXXXX';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 20),

                      // Section: Preferences
                      const _SectionHeader(title: 'Preferences'),
                      const SizedBox(height: 12),

                      // Gender
                      _buildCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.wc_outlined,
                                  color: Colors.deepPurple,
                                  size: 18,
                                ),
                                SizedBox(width: 8),
                                Text(
                                  'Gender',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              //drop down menu
                              children: ['Male', 'Female', 'Other']
                                  .map(
                                    (gender) => Expanded(
                                      child: GestureDetector(
                                        onTap: () => setState(
                                          () => _selectedGender = gender,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 10,
                                          ),
                                          margin: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          decoration: BoxDecoration(
                                            color: _selectedGender == gender
                                                ? Colors.deepPurple
                                                : Colors.grey.shade100,
                                            borderRadius: BorderRadius.circular(
                                              10,
                                            ),
                                            border: Border.all(
                                              color: _selectedGender == gender
                                                  ? Colors.deepPurple
                                                  : Colors.grey.shade300,
                                            ),
                                          ),
                                          child: Text(
                                            gender,
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: _selectedGender == gender
                                                  ? Colors.white
                                                  : Colors.grey.shade600,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 14),

                      // Category Dropdown
                      DropdownButtonFormField<String>(
                        value: _selectedCategory,
                        decoration: InputDecoration(
                          labelText: 'Account Type',
                          hintText: 'Select account type',
                          prefixIcon: const Icon(
                            Icons.manage_accounts_outlined,
                            color: Colors.deepPurple,
                          ),
                          filled: true,
                          fillColor: Colors.white,
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 14,
                            horizontal: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Colors.deepPurple,
                              width: 1.5,
                            ),
                          ),
                          errorBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                              color: Colors.red,
                              width: 1.5,
                            ),
                          ),
                        ),
                        icon: const Icon(
                          Icons.keyboard_arrow_down,
                          color: Colors.deepPurple,
                        ),
                        items: _categories
                            .map(
                              (cat) => DropdownMenuItem(
                                value: cat,
                                child: Row(
                                  children: [
                                    Icon(
                                      cat == 'Landlord' //landlord
                                          ? Icons.home_work_outlined
                                          : cat == 'Admin' //admin
                                              ? Icons
                                                  .admin_panel_settings_outlined
                                              : Icons.person_outline,
                                      size: 18,
                                      color: Colors.deepPurple,
                                    ),
                                    const SizedBox(width: 10),
                                    Text(cat),
                                  ],
                                ),
                              ),
                            )
                            .toList(),
                        validator:
                            (val) => //error                      no error
                                val == null
                                    ? 'Please select account type'
                                    : null,
                        onChanged: (val) =>
                            setState(() => _selectedCategory = val),
                      ),

                      const SizedBox(height: 28),

                      // ── Register Button ──
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: (_isLoading || _isCheckingEmail)
                              ? null
                              : _registerUser,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.deepPurple,
                            disabledBackgroundColor: Colors.deepPurple.shade200,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: (_isLoading || _isCheckingEmail)
                              ? Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        color: Colors.white,
                                        strokeWidth: 2.5,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Text(
                                      _isCheckingEmail
                                          ? 'Validating email...'
                                          : 'Creating account...',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                )
                              : const Text(
                                  'Create Account',
                                  style: TextStyle(
                                    fontSize: 16,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Login Link
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text(
                            'Already have an account? ',
                            style: TextStyle(color: Colors.grey, fontSize: 13),
                          ),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: const Text(
                              'Login',
                              style: TextStyle(
                                color: Colors.deepPurple,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 30),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  //  REUSABLE FIELD BUILDER

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    bool readOnly = false,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    void Function(String)? onChanged,
    void Function()? onTap,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: readOnly,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      onChanged: onChanged,
      onTap: onTap,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        labelStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        floatingLabelStyle: const TextStyle(
          color: Colors.deepPurple,
          fontSize: 13,
        ),
        prefixIcon: Icon(icon, color: Colors.deepPurple),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.deepPurple, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
      ),
    );
  }

  // ── Password field builder ──
  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool obscure,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscure,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        labelStyle: const TextStyle(color: Colors.grey, fontSize: 13),
        floatingLabelStyle: const TextStyle(
          color: Colors.deepPurple,
          fontSize: 13,
        ),
        prefixIcon: const Icon(Icons.lock_outline, color: Colors.deepPurple),
        suffixIcon: IconButton(
          icon: Icon(
            obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
            color: Colors.grey,
            size: 20,
          ),
          onPressed: onToggle,
        ),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.deepPurple, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Colors.red, width: 1.5),
        ),
      ),
    );
  }

  // ── White card wrapper ──
  Widget _buildCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: child,
    );
  }
}

// ── Section Header ──
class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: Colors.deepPurple,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}
