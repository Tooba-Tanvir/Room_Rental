//profile setting
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';

// ⚠️ Replace this import with your actual login screen path
import '../../../loginsignup/login.dart';

class ProfileSettingsScreen extends StatefulWidget {
  const ProfileSettingsScreen({Key? key}) : super(key: key);

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final String landlordId = FirebaseAuth.instance.currentUser!.uid;
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _cnicController = TextEditingController();
  final TextEditingController _accountController = TextEditingController();

  // ── NEW: Bank Transfer extra fields ──
  final TextEditingController _bankNameController = TextEditingController();
  final TextEditingController _ibanController = TextEditingController();

  String _profileImageUrl = '';
  String _email = '';

  // ── null means "not selected yet" ──
  String? _selectedPaymentMethod;
  bool _isLoading = false;
  bool _isSaving = false;
  File? _pickedImage;

  final List<String> _paymentMethods = [
    'JazzCash',
    'EasyPaisa',
    'Bank Transfer',
  ];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    _addressController.dispose();
    _cnicController.dispose();
    _accountController.dispose();
    _bankNameController.dispose();
    _ibanController.dispose();
    super.dispose();
  }

  // ---- Load Profile ----
  void _loadProfile() async {
    setState(() => _isLoading = true);

    final doc = await FirebaseFirestore.instance
        .collection('users')
        .doc(landlordId)
        .get();

    if (doc.exists) {
      final data = doc.data()!;
      setState(() {
        _nameController.text = data['name'] ?? '';
        _phoneController.text = data['phone'] ?? '';
        _bioController.text = data['bio'] ?? '';
        _addressController.text = data['address'] ?? '';
        _cnicController.text = data['cnic'] ?? '';
        _accountController.text = data['accountNumber'] ?? '';
        _bankNameController.text = data['bankName'] ?? '';
        _ibanController.text = data['ibanNumber'] ?? '';
        _profileImageUrl = data['profileImage'] ?? '';
        _email = data['email'] ?? '';
        // ── restore saved method; null if never saved ──
        final saved = data['paymentMethod'];
        _selectedPaymentMethod =
            (saved != null && _paymentMethods.contains(saved)) ? saved : null;
      });
    }

    setState(() => _isLoading = false);
  }

  // ---- Pick Image ----
  void _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => _pickedImage = File(picked.path));
    }
  }

  // ---- Upload Image to Firebase Storage ----
  Future<String?> _uploadImage(File image) async {
    try {
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_images')
          .child('$landlordId.jpg');
      await ref.putFile(image);
      return await ref.getDownloadURL();
    } catch (e) {
      return null;
    }
  }

  // ---- Save Profile ----
  void _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    String imageUrl = _profileImageUrl;

    if (_pickedImage != null) {
      final uploaded = await _uploadImage(_pickedImage!);
      if (uploaded != null) imageUrl = uploaded;
    }

    // ── Build payment map based on selected method ──
    final Map<String, dynamic> paymentData = {
      'paymentMethod': _selectedPaymentMethod,
    };
    if (_selectedPaymentMethod == 'JazzCash' ||
        _selectedPaymentMethod == 'EasyPaisa') {
      paymentData['accountNumber'] = _accountController.text.trim();
      paymentData['bankName'] = '';
      paymentData['ibanNumber'] = '';
    } else if (_selectedPaymentMethod == 'Bank Transfer') {
      paymentData['bankName'] = _bankNameController.text.trim();
      paymentData['accountNumber'] = _accountController.text.trim();
      paymentData['ibanNumber'] = _ibanController.text.trim();
    }

    await FirebaseFirestore.instance
        .collection('users')
        .doc(landlordId)
        .update({
      'name': _nameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'bio': _bioController.text.trim(),
      'address': _addressController.text.trim(),
      'cnic': _cnicController.text.trim(),
      'profileImage': imageUrl,
      'updatedAt': FieldValue.serverTimestamp(),
      ...paymentData,
    });

    setState(() {
      _isSaving = false;
      _profileImageUrl = imageUrl;
      _pickedImage = null;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // ── Auto-format phone: 03XX-XXXXXXX (dash after 5 digits) ──
  String _formatPhone(String value) {
    final digits = value.replaceAll('-', '');
    if (digits.length <= 5) return digits;
    return '${digits.substring(0, 5)}-${digits.substring(5)}';
  }

  // ── Auto-format CNIC: XXXXX-XXXXXXX-X (dash after 5, dash after 12) ──
  String _formatCnic(String value) {
    final digits = value.replaceAll('-', '');
    if (digits.length <= 5) return digits;
    if (digits.length <= 12) {
      return '${digits.substring(0, 5)}-${digits.substring(5)}';
    }
    return '${digits.substring(0, 5)}-${digits.substring(5, 12)}-${digits.substring(12)}';
  }

  // ---- Change Password ----
  void _showChangePasswordDialog() {
    final TextEditingController currentPassController = TextEditingController();
    final TextEditingController newPassController = TextEditingController();
    final TextEditingController confirmPassController = TextEditingController();
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Text('Change Password'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPassController,
                obscureText: obscureCurrent,
                decoration: InputDecoration(
                  hintText: 'Current password',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    onPressed: () => setDialogState(
                        () => obscureCurrent = !obscureCurrent),
                    icon: Icon(
                      obscureCurrent
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPassController,
                obscureText: obscureNew,
                decoration: InputDecoration(
                  hintText: 'New password',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    onPressed: () =>
                        setDialogState(() => obscureNew = !obscureNew),
                    icon: Icon(
                      obscureNew ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmPassController,
                obscureText: obscureConfirm,
                decoration: InputDecoration(
                  hintText: 'Confirm new password',
                  filled: true,
                  fillColor: Colors.grey.shade100,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide.none,
                  ),
                  suffixIcon: IconButton(
                    onPressed: () => setDialogState(
                        () => obscureConfirm = !obscureConfirm),
                    icon: Icon(
                      obscureConfirm
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (newPassController.text != confirmPassController.text) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Passwords do not match'),
                      backgroundColor: Colors.red,
                    ),
                  );
                  return;
                }
                try {
                  final user = FirebaseAuth.instance.currentUser!;
                  final cred = EmailAuthProvider.credential(
                    email: user.email!,
                    password: currentPassController.text,
                  );
                  await user.reauthenticateWithCredential(cred);
                  await user.updatePassword(newPassController.text);
                  if (context.mounted) Navigator.pop(context);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Password changed successfully'),
                        backgroundColor: Colors.green,
                      ),
                    );
                  }
                } catch (e) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Current password is incorrect'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepPurple,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text('Update'),
            ),
          ],
        ),
      ),
    );
  }

  // ---- Logout ----
  void _logout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (context.mounted) {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(
                    builder: (_) => LoginScreen(),
                  ),
                  (route) => false,
                );
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ── Helpers for payment section ──
    final bool methodSelected = _selectedPaymentMethod != null;
    final bool isMobileWallet = _selectedPaymentMethod == 'JazzCash' ||
        _selectedPaymentMethod == 'EasyPaisa';
    final bool isBankTransfer = _selectedPaymentMethod == 'Bank Transfer';

    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Profile Settings',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveProfile,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Text(
                    'Save',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.deepPurple),
            )
          : Form(
              key: _formKey,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // =====================
                    // Profile Photo Section
                    // =====================
                    Center(
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 55,
                                backgroundColor:
                                    Colors.deepPurple.shade100,
                                backgroundImage: _pickedImage != null
                                    ? FileImage(_pickedImage!)
                                    : _profileImageUrl.isNotEmpty
                                        ? NetworkImage(_profileImageUrl)
                                            as ImageProvider
                                        : null,
                                child: _pickedImage == null &&
                                        _profileImageUrl.isEmpty
                                    ? const Icon(
                                        Icons.person,
                                        color: Colors.deepPurple,
                                        size: 55,
                                      )
                                    : null,
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: GestureDetector(
                                  onTap: _pickImage,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: Colors.deepPurple,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _email,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),

                    // =====================
                    // Personal Info Section
                    // =====================
                    const _SectionHeader(
                      icon: Icons.person_outline,
                      title: 'Personal Information',
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
                      children: [
                        _FormField(
                          controller: _nameController,
                          label: 'Full Name',
                          hint: 'Enter your full name',
                          icon: Icons.person_outline,
                          validator: (val) =>
                              val == null || val.isEmpty
                                  ? 'Name is required'
                                  : null,
                        ),
                        const SizedBox(height: 14),

                        // ── Phone: 03XXX-XXXXXXX (12 chars) ──
                        _PhoneField(
                          controller: _phoneController,
                          label: 'Phone Number',
                          hint: '03XXX-XXXXXXX',
                          icon: Icons.phone_outlined,
                          isRequired: true,
                          formatFn: _formatPhone,
                        ),
                        const SizedBox(height: 14),

                        _FormField(
                          controller: _addressController,
                          label: 'Address',
                          hint: 'Enter your address',
                          icon: Icons.location_on_outlined,
                        ),
                        const SizedBox(height: 14),
                        _FormField(
                          controller: _bioController,
                          label: 'Bio',
                          hint: 'Write something about yourself',
                          icon: Icons.info_outline,
                          maxLines: 3,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // =====================
                    // Verification Section
                    // =====================
                    const _SectionHeader(
                      icon: Icons.verified_user_outlined,
                      title: 'Verification Documents',
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
                      children: [
                        // ── CNIC: XXXXX-XXXXXXX-X (15 chars) ──
                        _CnicField(
                          controller: _cnicController,
                          formatFn: _formatCnic,
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final picker = ImagePicker();
                            await picker.pickImage(
                                source: ImageSource.gallery);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('CNIC document uploaded'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          },
                          icon: const Icon(
                            Icons.upload_file_outlined,
                            size: 18,
                          ),
                          label: const Text('Upload CNIC Document'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.deepPurple,
                            side: const BorderSide(
                                color: Colors.deepPurple),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            minimumSize:
                                const Size(double.infinity, 48),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // =====================
                    // Payment Details Section
                    // =====================
                    const _SectionHeader(
                      icon: Icons.account_balance_wallet_outlined,
                      title: 'Payment Details',
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
                      children: [
                        const Text(
                          'Payment Method',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 6),

                        // ── Dropdown with null "Select" placeholder ──
                        DropdownButtonFormField<String>(
                          value: _selectedPaymentMethod,
                          hint: const Text('Select payment method'),
                          decoration: InputDecoration(
                            filled: true,
                            fillColor: Colors.grey.shade100,
                            prefixIcon: const Icon(
                              Icons.payment_outlined,
                              color: Colors.deepPurple,
                            ),
                            contentPadding:
                                const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius:
                                  BorderRadius.circular(10),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          items: _paymentMethods.map((method) {
                            return DropdownMenuItem(
                              value: method,
                              child: Text(method),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedPaymentMethod = val;
                              // Clear fields when method changes
                              _accountController.clear();
                              _bankNameController.clear();
                              _ibanController.clear();
                            });
                          },
                        ),

                        // ── JazzCash / EasyPaisa: account number only ──
                        if (isMobileWallet) ...[
                          const SizedBox(height: 14),
                          _FormField(
                            controller: _accountController,
                            label: 'Account Number',
                            hint: 'Enter mobile account number',
                            icon: Icons.numbers_outlined,
                            keyboardType: TextInputType.number,
                          ),
                        ],

                        // ── Bank Transfer: bank name + account number + IBAN ──
                        if (isBankTransfer) ...[
                          const SizedBox(height: 14),
                          _FormField(
                            controller: _bankNameController,
                            label: 'Bank Name',
                            hint: 'Enter your bank name',
                            icon: Icons.account_balance_outlined,
                          ),
                          const SizedBox(height: 14),
                          _FormField(
                            controller: _accountController,
                            label: 'Account Number',
                            hint: 'Enter your account number',
                            icon: Icons.numbers_outlined,
                            keyboardType: TextInputType.number,
                          ),
                          const SizedBox(height: 14),
                          _FormField(
                            controller: _ibanController,
                            label: 'IBAN Number',
                            hint: 'e.g. PK36SCBL0000001123456702',
                            icon: Icons.code_outlined,
                          ),
                        ],

                        // ── Nothing selected: disabled placeholder ──
                        if (!methodSelected) ...[
                          const SizedBox(height: 14),
                          _FormField(
                            controller: _accountController,
                            label: 'Account Number',
                            hint: 'Select a payment method first',
                            icon: Icons.numbers_outlined,
                            keyboardType: TextInputType.number,
                            enabled: false,
                          ),
                        ],
                      ],
                    ),

                    const SizedBox(height: 20),

                    // =====================
                    // Security Section
                    // =====================
                    const _SectionHeader(
                      icon: Icons.security_outlined,
                      title: 'Security',
                    ),
                    const SizedBox(height: 12),
                    _buildCard(
                      children: [
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius:
                                  BorderRadius.circular(8),
                            ),
                            child: Icon(
                              Icons.lock_outline,
                              color: Colors.blue.shade700,
                              size: 20,
                            ),
                          ),
                          title: const Text(
                            'Change Password',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Update your account password',
                            style: TextStyle(fontSize: 12),
                          ),
                          trailing: const Icon(
                            Icons.arrow_forward_ios,
                            size: 14,
                          ),
                          onTap: _showChangePasswordDialog,
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // =====================
                    // Save Button
                    // =====================
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        onPressed: _isSaving ? null : _saveProfile,
                        icon: _isSaving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.save_outlined),
                        label: Text(
                          _isSaving ? 'Saving...' : 'Save Changes',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 12),

                    // =====================
                    // Logout Button
                    // =====================
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: _logout,
                        icon: const Icon(Icons.logout),
                        label: const Text(
                          'Logout',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: 30),
                  ],
                ),
              ),
            ),
    );
  }

  // ---- Build Card ----
  Widget _buildCard({required List<Widget> children}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.shade200,
            blurRadius: 6,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

// =====================
// Section Header
// =====================
class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SectionHeader({required this.icon, required this.title});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.deepPurple, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
}

// =====================
// Generic Form Field Widget
// =====================
class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final TextInputType keyboardType;
  final int maxLines;
  final String? Function(String?)? validator;
  final bool enabled; // ← NEW

  const _FormField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.keyboardType = TextInputType.text,
    this.maxLines = 1,
    this.validator,
    this.enabled = true, // ← NEW default
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          maxLines: maxLines,
          validator: validator,
          enabled: enabled, // ← NEW
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(
              icon,
              color: enabled ? Colors.deepPurple : Colors.grey,
            ),
            filled: true,
            fillColor: enabled ? Colors.grey.shade100 : Colors.grey.shade200,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
          ),
        ),
      ],
    );
  }
}

// =====================
// Phone Field Widget
// Format: 03XXX-XXXXXXX (12 chars: 5 digits + '-' + 7 digits)
// =====================
class _PhoneField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final bool isRequired;
  final String Function(String) formatFn;

  const _PhoneField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    required this.formatFn,
    this.isRequired = false,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.phone,
          maxLength: 12, // 5 digits + '-' + 7 digits
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
            TextInputFormatter.withFunction((oldValue, newValue) {
              if (newValue.text.length < oldValue.text.length) {
                return newValue; // allow backspace freely
              }
              final formatted = formatFn(newValue.text);
              return TextEditingValue(
                text: formatted,
                selection:
                    TextSelection.collapsed(offset: formatted.length),
              );
            }),
          ],
          validator: (val) {
            if (isRequired && (val == null || val.trim().isEmpty)) {
              return 'Phone is required';
            }
            if (val != null && val.trim().isNotEmpty) {
              if (!RegExp(r'^\d{5}-\d{7}$').hasMatch(val.trim())) {
                return 'Format must be 03XXX-XXXXXXX (12 characters)';
              }
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: Colors.deepPurple),
            counterText: '', // hide maxLength counter
            filled: true,
            fillColor: Colors.grey.shade100,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
          ),
        ),
      ],
    );
  }
}

// =====================
// CNIC Field Widget
// Format: XXXXX-XXXXXXX-X (15 chars: 5 digits + '-' + 7 digits + '-' + 1 digit)
// =====================
class _CnicField extends StatelessWidget {
  final TextEditingController controller;
  final String Function(String) formatFn;

  const _CnicField({
    required this.controller,
    required this.formatFn,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'CNIC Number',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: TextInputType.number,
          maxLength: 15, // 5 + '-' + 7 + '-' + 1
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[\d-]')),
            TextInputFormatter.withFunction((oldValue, newValue) {
              if (newValue.text.length < oldValue.text.length) {
                return newValue; // allow backspace freely
              }
              final formatted = formatFn(newValue.text);
              return TextEditingValue(
                text: formatted,
                selection:
                    TextSelection.collapsed(offset: formatted.length),
              );
            }),
          ],
          validator: (val) {
            if (val == null || val.trim().isEmpty) {
              return null; // CNIC is optional
            }
            if (!RegExp(r'^\d{5}-\d{7}-\d{1}$').hasMatch(val.trim())) {
              return 'Format must be XXXXX-XXXXXXX-X (15 characters)';
            }
            return null;
          },
          decoration: InputDecoration(
            hintText: 'XXXXX-XXXXXXX-X',
            prefixIcon:
                const Icon(Icons.badge_outlined, color: Colors.deepPurple),
            counterText: '',
            filled: true,
            fillColor: Colors.grey.shade100,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
          ),
        ),
      ],
    );
  }
}