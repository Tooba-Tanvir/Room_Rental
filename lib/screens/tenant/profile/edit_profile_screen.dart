// edit_profile_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({Key? key}) : super(key: key);

  @override
  State<EditProfileScreen> createState() =>
      _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  // ── Controllers ──
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _cnicController = TextEditingController();
  final _emergencyContactController = TextEditingController();
  final _occupationController = TextEditingController();

  // ── State ──
  bool _isLoading = false;
  bool _isFetching = true;
  String _profileImageUrl = '';
  File? _pickedImageFile;
  String _selectedGender = '';

  final List<String> _genderOptions = ['Male', 'Female', 'Other'];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cnicController.dispose();
    _emergencyContactController.dispose();
    _occupationController.dispose();
    super.dispose();
  }

  // ✅ Load existing profile data
  Future<void> _loadProfile() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get();

      final data = doc.data() as Map<String, dynamic>? ?? {};

      if (mounted) {
        setState(() {
          _nameController.text = data['name'] ?? '';
          _phoneController.text = data['phone'] ?? '';
          _addressController.text = data['address'] ?? '';
          _cnicController.text = data['cnic'] ?? '';
          _emergencyContactController.text =
              data['emergencyContact'] ?? '';
          _occupationController.text = data['occupation'] ?? '';
          _profileImageUrl = data['profileImage'] ?? '';
          _selectedGender = data['gender'] ?? '';
          _isFetching = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isFetching = false);
      }
    }
  }

  // ✅ Pick image from gallery or camera
  Future<void> _pickImage(ImageSource source) async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        imageQuality: 75,
        maxWidth: 800,
        maxHeight: 800,
      );
      if (picked != null && mounted) {
        setState(() => _pickedImageFile = File(picked.path));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not pick image: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Show image source picker bottom sheet ──
  void _showImageSourceSheet() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Update Profile Photo',
              style: TextStyle(
                  fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.gallery);
                  },
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                            Icons.photo_library_outlined,
                            color: Colors.deepPurple,
                            size: 30),
                      ),
                      const SizedBox(height: 8),
                      const Text('Gallery',
                          style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.camera);
                  },
                  child: Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.deepPurple.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                            Icons.camera_alt_outlined,
                            color: Colors.deepPurple,
                            size: 30),
                      ),
                      const SizedBox(height: 8),
                      const Text('Camera',
                          style: TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                if (_profileImageUrl.isNotEmpty ||
                    _pickedImageFile != null)
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _pickedImageFile = null;
                        _profileImageUrl = '';
                      });
                    },
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.delete_outline,
                              color: Colors.red, size: 30),
                        ),
                        const SizedBox(height: 8),
                        const Text('Remove',
                            style: TextStyle(
                                fontSize: 13, color: Colors.red)),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // ✅ Upload image to Firebase Storage
  Future<String?> _uploadImage(String uid) async {
    if (_pickedImageFile == null) return null;

    try {
      final ref = FirebaseStorage.instance
          .ref()
          .child('profile_images')
          .child('$uid.jpg');

      final uploadTask = ref.putFile(
        _pickedImageFile!,
        SettableMetadata(contentType: 'image/jpeg'),
      );

      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      throw Exception('Image upload failed: $e');
    }
  }

  // ✅ Save profile to Firestore
  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) throw Exception('User not logged in');

      String? newImageUrl;
      if (_pickedImageFile != null) {
        newImageUrl = await _uploadImage(uid);
      }

      final Map<String, dynamic> updateData = {
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim(),
        'cnic': _cnicController.text.trim(),
        'emergencyContact':
            _emergencyContactController.text.trim(),
        'occupation': _occupationController.text.trim(),
        'gender': _selectedGender,
        'updatedAt': FieldValue.serverTimestamp(),
      };

      if (newImageUrl != null) {
        updateData['profileImage'] = newImageUrl;
      } else if (_profileImageUrl.isEmpty &&
          _pickedImageFile == null) {
        updateData['profileImage'] = '';
      }

      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .update(updateData);

      setState(() => _isLoading = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('Profile updated successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Update failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // ── Auto-format phone: 03XXX-XXXXXXX (dash after 5 digits) ──
  String _formatPhone(String value) {
    final digits = value.replaceAll('-', '');
    if (digits.length <= 5) return digits;
    return '${digits.substring(0, 5)}-${digits.substring(5)}';
  }

  // ── Auto-format CNIC: XXXXX-XXXXXXX-X (dash after 5 and after 12) ──
  String _formatCnic(String value) {
    final digits = value.replaceAll('-', '');
    if (digits.length <= 5) return digits;
    if (digits.length <= 12) {
      return '${digits.substring(0, 5)}-${digits.substring(5)}';
    }
    return '${digits.substring(0, 5)}-${digits.substring(5, 12)}-${digits.substring(12)}';
  }

  // ── Shared InputDecoration builder ──
  InputDecoration _fieldDecoration({
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      hintStyle: const TextStyle(color: Colors.grey, fontSize: 13),
      prefixIcon: Icon(icon, color: Colors.deepPurple, size: 22),
      counterText: '',
      filled: true,
      fillColor: Colors.white,
      labelStyle: const TextStyle(color: Colors.grey, fontSize: 13),
      floatingLabelStyle:
          const TextStyle(color: Colors.deepPurple, fontSize: 13),
      contentPadding:
          const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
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
        borderSide:
            const BorderSide(color: Colors.deepPurple, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Colors.red, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Edit Profile',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          if (!_isFetching)
            TextButton(
              onPressed: _isLoading ? null : _saveProfile,
              child: const Text(
                'Save',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                ),
              ),
            ),
        ],
      ),
      body: _isFetching
          ? const Center(
              child: CircularProgressIndicator(
                  color: Colors.deepPurple))
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ══════════════════════════════
                    //  PROFILE IMAGE SECTION
                    // ══════════════════════════════
                    Center(
                      child: Column(
                        children: [
                          GestureDetector(
                            onTap: _showImageSourceSheet,
                            child: Stack(
                              children: [
                                CircleAvatar(
                                  radius: 58,
                                  backgroundColor:
                                      Colors.deepPurple.shade100,
                                  backgroundImage: _pickedImageFile !=
                                          null
                                      ? FileImage(_pickedImageFile!)
                                          as ImageProvider
                                      : _profileImageUrl.isNotEmpty
                                          ? NetworkImage(
                                              _profileImageUrl)
                                          : null,
                                  child: (_pickedImageFile == null &&
                                          _profileImageUrl.isEmpty)
                                      ? const Icon(Icons.person,
                                          size: 58,
                                          color: Colors.deepPurple)
                                      : null,
                                ),
                                Positioned(
                                  bottom: 4,
                                  right: 4,
                                  child: Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: const BoxDecoration(
                                      color: Colors.deepPurple,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(
                                        Icons.camera_alt,
                                        color: Colors.white,
                                        size: 18),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextButton(
                            onPressed: _showImageSourceSheet,
                            child: const Text(
                              'Change Profile Photo',
                              style: TextStyle(
                                  color: Colors.deepPurple,
                                  fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 8),

                    // ══════════════════════════════
                    //  SECTION — Personal Info
                    // ══════════════════════════════
                    _FormSectionHeader(title: 'Personal Information'),
                    const SizedBox(height: 12),

                    // Full Name
                    _buildTextField(
                      controller: _nameController,
                      label: 'Full Name',
                      hint: 'Enter your full name',
                      icon: Icons.person_outline,
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Full name is required';
                        }
                        if (val.trim().length < 3) {
                          return 'Name must be at least 3 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),

                    // ── Phone: 03XX-XXXXXXX (12 chars: 4 digits + '-' + 8 digits) ──
                    TextFormField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      maxLength: 12,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[\d-]')),
                        TextInputFormatter.withFunction(
                            (oldValue, newValue) {
                          if (newValue.text.length <
                              oldValue.text.length) {
                            return newValue;
                          }
                          final formatted =
                              _formatPhone(newValue.text);
                          return TextEditingValue(
                            text: formatted,
                            selection: TextSelection.collapsed(
                                offset: formatted.length),
                          );
                        }),
                      ],
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'Phone number is required';
                        }
                        if (!RegExp(r'^\d{5}-\d{7}$')
                            .hasMatch(val.trim())) {
                          return 'Format must be 03XX-XXXXXXX (12 characters)';
                        }
                        return null;
                      },
                      decoration: _fieldDecoration(
                        label: 'Phone Number',
                        hint: '03XX-XXXXXXX',
                        icon: Icons.phone_outlined,
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Gender
                    _FormSectionLabel(label: 'Gender'),
                    const SizedBox(height: 8),
                    Row(
                      children: _genderOptions.map((gender) {
                        final isSelected =
                            _selectedGender == gender;
                        return GestureDetector(
                          onTap: () => setState(
                              () => _selectedGender = gender),
                          child: Container(
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 10),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? Colors.deepPurple
                                  : Colors.white,
                              borderRadius:
                                  BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? Colors.deepPurple
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: Text(
                              gender,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? Colors.white
                                    : Colors.grey.shade700,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),

                    // Occupation
                    _buildTextField(
                      controller: _occupationController,
                      label: 'Occupation',
                      hint: 'e.g. Engineer, Student, Doctor',
                      icon: Icons.work_outline,
                    ),
                    const SizedBox(height: 24),

                    // ══════════════════════════════
                    //  SECTION — Address & Identity
                    // ══════════════════════════════
                    _FormSectionHeader(
                        title: 'Address & Identity'),
                    const SizedBox(height: 12),

                    // Current Address
                    _buildTextField(
                      controller: _addressController,
                      label: 'Current Address',
                      hint: 'Street, area, city',
                      icon: Icons.home_outlined,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 14),

                    // ── CNIC: XXXXX-XXXXXXX-X (15 chars: 5 digits + '-' + 7 digits + '-' + 1 digit) ──
                    TextFormField(
                      controller: _cnicController,
                      keyboardType: TextInputType.number,
                      maxLength: 15,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[\d-]')),
                        TextInputFormatter.withFunction(
                            (oldValue, newValue) {
                          if (newValue.text.length <
                              oldValue.text.length) {
                            return newValue;
                          }
                          final formatted =
                              _formatCnic(newValue.text);
                          return TextEditingValue(
                            text: formatted,
                            selection: TextSelection.collapsed(
                                offset: formatted.length),
                          );
                        }),
                      ],
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return null; // CNIC is optional
                        }
                        if (!RegExp(r'^\d{5}-\d{7}-\d{1}$')
                            .hasMatch(val.trim())) {
                          return 'Format must be XXXXX-XXXXXXX-X (15 characters)';
                        }
                        return null;
                      },
                      decoration: _fieldDecoration(
                        label: 'CNIC Number',
                        hint: 'XXXXX-XXXXXXX-X',
                        icon: Icons.credit_card_outlined,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ══════════════════════════════
                    //  SECTION — Emergency Contact
                    // ══════════════════════════════
                    _FormSectionHeader(
                        title: 'Emergency Contact'),
                    const SizedBox(height: 12),

                    // ── Emergency Contact (same phone format) ──
                    TextFormField(
                      controller: _emergencyContactController,
                      keyboardType: TextInputType.phone,
                      maxLength: 12,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(
                            RegExp(r'[\d-]')),
                        TextInputFormatter.withFunction(
                            (oldValue, newValue) {
                          if (newValue.text.length <
                              oldValue.text.length) {
                            return newValue;
                          }
                          final formatted =
                              _formatPhone(newValue.text);
                          return TextEditingValue(
                            text: formatted,
                            selection: TextSelection.collapsed(
                                offset: formatted.length),
                          );
                        }),
                      ],
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return null; // optional
                        }
                        if (!RegExp(r'^\d{5}-\d{7}$')
                            .hasMatch(val.trim())) {
                          return 'Format must be 03XXX-XXXXXXX (12 characters)';
                        }
                        return null;
                      },
                      decoration: _fieldDecoration(
                        label: 'Emergency Contact Number',
                        hint: '03XXX-XXXXXXX',
                        icon: Icons.emergency_outlined,
                      ),
                    ),
                    const SizedBox(height: 32),

                    // ══════════════════════════════
                    //  SAVE BUTTON
                    // ══════════════════════════════
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _saveProfile,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.deepPurple,
                          disabledBackgroundColor:
                              Colors.deepPurple.shade200,
                          padding: const EdgeInsets.symmetric(
                              vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius:
                                BorderRadius.circular(14),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                height: 22,
                                width: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Save Changes',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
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

  // ── Reusable text field builder ──
  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        hintStyle:
            const TextStyle(color: Colors.grey, fontSize: 13),
        prefixIcon: Icon(icon, color: Colors.deepPurple, size: 22),
        filled: true,
        fillColor: Colors.white,
        labelStyle:
            const TextStyle(color: Colors.grey, fontSize: 13),
        floatingLabelStyle: const TextStyle(
            color: Colors.deepPurple, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(
            vertical: 14, horizontal: 16),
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
              color: Colors.deepPurple, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: Colors.red, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: Colors.red, width: 1.5),
        ),
      ),
    );
  }
}

// ── Form Section Header ──
class _FormSectionHeader extends StatelessWidget {
  final String title;
  const _FormSectionHeader({required this.title});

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

// ── Form Field Label ──
class _FormSectionLabel extends StatelessWidget {
  final String label;
  const _FormSectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(color: Colors.grey, fontSize: 13),
    );
  }
}