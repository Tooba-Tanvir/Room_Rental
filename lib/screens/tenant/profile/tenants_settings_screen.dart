// tenant_settings_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class TenantSettingsScreen extends StatefulWidget {
  const TenantSettingsScreen({Key? key}) : super(key: key);

  @override
  State<TenantSettingsScreen> createState() =>
      _TenantSettingsScreenState();
}

class _TenantSettingsScreenState
    extends State<TenantSettingsScreen> {
  // Notification toggles
  bool _bookingNotifications = true;
  bool _paymentNotifications = true;
  bool _messageNotifications = true;
  bool _promotionalNotifications = false;

  // Privacy toggles 
  bool _showProfileToLandlords = true;
  bool _showPhoneToLandlords = false;

  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  // Load settings from Firestore
  Future<void> _loadSettings() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('user_settings')
          .doc(uid)
          .get();

      // Null-safe
      final data = doc.data() as Map<String, dynamic>? ?? {};
//by defualt
      if (mounted) {
        setState(() {
          _bookingNotifications =
              data['bookingNotifications'] ?? true;
          _paymentNotifications =
              data['paymentNotifications'] ?? true;
          _messageNotifications =
              data['messageNotifications'] ?? true;
          _promotionalNotifications =
              data['promotionalNotifications'] ?? false;
          _showProfileToLandlords =
              data['showProfileToLandlords'] ?? true;
          _showPhoneToLandlords =
              data['showPhoneToLandlords'] ?? false;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  //Save settings to Firestore
  Future<void> _saveSettings() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance
          .collection('user_settings')
          .doc(uid)
          .set({
        'bookingNotifications': _bookingNotifications,
        'paymentNotifications': _paymentNotifications,
        'messageNotifications': _messageNotifications,
        'promotionalNotifications': _promotionalNotifications,
        'showProfileToLandlords': _showProfileToLandlords,
        'showPhoneToLandlords': _showPhoneToLandlords,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      setState(() => _isSaving = false);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('Settings saved successfully!'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      setState(() => _isSaving = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save settings: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  // Change password
  Future<void> _changePassword() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.email == null) return;

    showDialog(
      context: context,
      builder: (_) => _ChangePasswordDialog(email: user.email!),
    );
  }

  // Delete account confirmation
  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded,
                color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Account',
                style: TextStyle(color: Colors.red)),
          ],
        ),
        content: const Text(
          'This will permanently delete your account and all your data. This action cannot be undone.',
          style: TextStyle(height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Delete Account',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) {
          // Delete user data
          await FirebaseFirestore.instance
              .collection('users')
              .doc(uid)
              .delete();
          await FirebaseFirestore.instance
              .collection('user_settings')
              .doc(uid)
              .delete();
        }
        await FirebaseAuth.instance.currentUser?.delete();
        if (mounted) {
          Navigator.of(context)
              .pushNamedAndRemoveUntil('/login', (r) => false);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Please re-login before deleting account.'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  // Logout
  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout'),
        content:
            const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.deepPurple,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Logout',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context)
            .pushNamedAndRemoveUntil('/login', (r) => false);
      }
    }
  }

  // Show about dialog 
  void _showAboutDialog() {
    showDialog(
      context: context,
      builder: (_) => AboutDialog(
        applicationName: 'Home Rental Marketplace',
        applicationVersion: '1.0.0',
        applicationIcon: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.deepPurple,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.home,
              color: Colors.white, size: 30),
        ),
        children: const [
          SizedBox(height: 10),
          Text(
            'A platform connecting tenants and landlords for seamless property rental in Pakistan.',
            style: TextStyle(fontSize: 13, height: 1.6),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      appBar: AppBar(
        title: const Text(
          'Settings',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.deepPurple,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
        actions: [
          // Save button
          if (!_isLoading)
            TextButton(
              onPressed: _isSaving ? null : _saveSettings,
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : const Text(
                      'Save',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15),
                    ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                  color: Colors.deepPurple))
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
             
                //  ACCOUNT SECTION
                
                _SettingsSectionHeader(
                    icon: Icons.person_outline,
                    title: 'Account'),
                const SizedBox(height: 10),

                _SettingsCard(
                  child: Column(
                    children: [
                      _SettingsNavItem(
                        icon: Icons.lock_outline,
                        label: 'Change Password',
                        subtitle: 'Update your login password',
                        onTap: _changePassword,
                      ),
                      _SettingsDivider(),
                      _SettingsNavItem(
                        icon: Icons.email_outlined,
                        label: 'Email Address',
                        subtitle: FirebaseAuth
                                .instance.currentUser?.email ??
                            'Not set',
                        onTap: null,
                        showChevron: false,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ══════════════════════════════
                //  NOTIFICATION SECTION
                // ══════════════════════════════
                _SettingsSectionHeader(
                    icon: Icons.notifications_outlined,
                    title: 'Notifications'),
                const SizedBox(height: 10),

                _SettingsCard(
                  child: Column(
                    children: [
                      _SettingsToggleItem(
                        icon: Icons.bookmark_outline,
                        iconColor: Colors.orange,
                        label: 'Booking Updates',
                        subtitle:
                            'Get notified about booking status',
                        value: _bookingNotifications,
                        onChanged: (val) => setState(
                            () => _bookingNotifications = val),
                      ),
                      _SettingsDivider(),
                      _SettingsToggleItem(
                        icon: Icons.account_balance_wallet_outlined,
                        iconColor: Colors.green,
                        label: 'Payment Alerts',
                        subtitle:
                            'Get notified about payments',
                        value: _paymentNotifications,
                        onChanged: (val) => setState(
                            () => _paymentNotifications = val),
                      ),
                      _SettingsDivider(),
                      _SettingsToggleItem(
                        icon: Icons.chat_outlined,
                        iconColor: Colors.deepPurple,
                        label: 'Message Notifications',
                        subtitle:
                            'Get notified about new messages',
                        value: _messageNotifications,
                        onChanged: (val) => setState(
                            () => _messageNotifications = val),
                      ),
                      _SettingsDivider(),
                      _SettingsToggleItem(
                        icon: Icons.campaign_outlined,
                        iconColor: Colors.blue,
                        label: 'Promotional Notifications',
                        subtitle:
                            'Receive offers and promotions',
                        value: _promotionalNotifications,
                        onChanged: (val) => setState(
                            () =>
                                _promotionalNotifications = val),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // ══════════════════════════════
                //  PRIVACY SECTION
                // ══════════════════════════════
                _SettingsSectionHeader(
                    icon: Icons.privacy_tip_outlined,
                    title: 'Privacy'),
                const SizedBox(height: 10),

                _SettingsCard(
                  child: Column(
                    children: [
                      _SettingsToggleItem(
                        icon: Icons.visibility_outlined,
                        iconColor: Colors.teal,
                        label: 'Show Profile to Landlords',
                        subtitle:
                            'Allow landlords to see your profile',
                        value: _showProfileToLandlords,
                        onChanged: (val) => setState(
                            () =>
                                _showProfileToLandlords = val),
                      ),
                      _SettingsDivider(),
                      _SettingsToggleItem(
                        icon: Icons.phone_outlined,
                        iconColor: Colors.indigo,
                        label: 'Show Phone to Landlords',
                        subtitle:
                            'Allow landlords to see your phone number',
                        value: _showPhoneToLandlords,
                        onChanged: (val) => setState(
                            () =>
                                _showPhoneToLandlords = val),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

             
                // ══════════════════════════════
                //  DANGER ZONE
                // ══════════════════════════════
                _SettingsSectionHeader(
                    icon: Icons.warning_amber_outlined,
                    title: 'Danger Zone',
                    color: Colors.red),
                const SizedBox(height: 10),

                _SettingsCard(
                  child: Column(
                    children: [
                      _SettingsNavItem(
                        icon: Icons.logout,
                        iconColor: Colors.red,
                        label: 'Logout',
                        subtitle: 'Sign out of your account',
                        labelColor: Colors.red,
                        onTap: _logout,
                      ),
                      _SettingsDivider(),
                      _SettingsNavItem(
                        icon: Icons.delete_forever_outlined,
                        iconColor: Colors.red,
                        label: 'Delete Account',
                        subtitle:
                            'Permanently delete your account',
                        labelColor: Colors.red,
                        onTap: _deleteAccount,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

              ],
            ),
    );
  }
}


//  CHANGE PASSWORD DIALOG

class _ChangePasswordDialog extends StatefulWidget {
  final String email;
  const _ChangePasswordDialog({required this.email});

  @override
  State<_ChangePasswordDialog> createState() =>
      _ChangePasswordDialogState();
}

class _ChangePasswordDialogState
    extends State<_ChangePasswordDialog> {
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _showCurrent = false;
  bool _showNew = false;
  bool _showConfirm = false;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submitChange() async {
    final current = _currentPasswordController.text.trim();
    final newPass = _newPasswordController.text.trim();
    final confirm = _confirmPasswordController.text.trim();

    if (current.isEmpty || newPass.isEmpty || confirm.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill all fields.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (newPass.length < 6) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('New password must be at least 6 characters.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    if (newPass != confirm) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('New passwords do not match.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      // Re-authenticate
      final credential = EmailAuthProvider.credential(
        email: widget.email,
        password: current,
      );
      await user.reauthenticateWithCredential(credential);
      // Update password
      await user.updatePassword(newPass);

      setState(() => _isLoading = false);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed successfully!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _isLoading = false);
      String msg = 'Password change failed.';
      if (e.code == 'wrong-password') {
        msg = 'Current password is incorrect.';
      } else if (e.code == 'weak-password') {
        msg = 'New password is too weak.';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(msg),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16)),
      title: const Text('Change Password',
          style: TextStyle(fontWeight: FontWeight.bold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PasswordField(
            controller: _currentPasswordController,
            label: 'Current Password',
            showPassword: _showCurrent,
            onToggle: () =>
                setState(() => _showCurrent = !_showCurrent),
          ),
          const SizedBox(height: 12),
          _PasswordField(
            controller: _newPasswordController,
            label: 'New Password',
            showPassword: _showNew,
            onToggle: () =>
                setState(() => _showNew = !_showNew),
          ),
          const SizedBox(height: 12),
          _PasswordField(
            controller: _confirmPasswordController,
            label: 'Confirm New Password',
            showPassword: _showConfirm,
            onToggle: () =>
                setState(() => _showConfirm = !_showConfirm),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isLoading ? null : _submitChange,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.deepPurple,
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8)),
          ),
          child: _isLoading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2),
                )
              : const Text('Update',
                  style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool showPassword;
  final VoidCallback onToggle;

  const _PasswordField({
    required this.controller,
    required this.label,
    required this.showPassword,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: !showPassword,
      decoration: InputDecoration(
        labelText: label,
        labelStyle:
            const TextStyle(color: Colors.grey, fontSize: 13),
        suffixIcon: IconButton(
          icon: Icon(
            showPassword
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            color: Colors.grey,
            size: 20,
          ),
          onPressed: onToggle,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide:
              const BorderSide(color: Colors.deepPurple),
        ),
        contentPadding: const EdgeInsets.symmetric(
            horizontal: 14, vertical: 12),
      ),
    );
  }
}

//  REUSABLE SETTINGS WIDGETS

class _SettingsSectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;

  const _SettingsSectionHeader({
    required this.icon,
    required this.title,
    this.color = Colors.deepPurple,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color == Colors.red
                ? Colors.red
                : Colors.grey.shade600,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }
}

class _SettingsCard extends StatelessWidget {
  final Widget child;
  const _SettingsCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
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
      child: child,
    );
  }
}

class _SettingsDivider extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      indent: 56,
      endIndent: 16,
      color: Colors.grey.shade100,
    );
  }
}

class _SettingsToggleItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsToggleItem({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        label,
        style: const TextStyle(
            fontSize: 14, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
            fontSize: 11, color: Colors.grey.shade500),
      ),
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: Colors.deepPurple,
      ),
    );
  }
}

class _SettingsNavItem extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String subtitle;
  final Color labelColor;
  final VoidCallback? onTap;
  final bool showChevron;

  const _SettingsNavItem({
    required this.icon,
    required this.label,
    required this.subtitle,
    this.iconColor = Colors.deepPurple,
    this.labelColor = Colors.black87,
    this.onTap,
    this.showChevron = true,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: labelColor,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
            fontSize: 11, color: Colors.grey.shade500),
      ),
      trailing: showChevron
          ? Icon(Icons.chevron_right,
              color: Colors.grey.shade400)
          : null,
    );
  }
}