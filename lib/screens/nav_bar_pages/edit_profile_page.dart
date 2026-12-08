import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart' hide AuthProvider;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/common/safe_network_image.dart';

class EditProfilePage extends StatefulWidget {
  const EditProfilePage({super.key});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _nameController;
  late TextEditingController _usernameController;
  late TextEditingController _bioController;

  Uint8List? _newImageBytes;
  bool _isCheckingUsername = false;
  bool? _usernameAvailable;
  bool _isSaving = false;
  String _errorMessage = '';
  String _originalUsername = '';

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).currentUserModel;
    _nameController = TextEditingController(text: user?.name ?? '');
    _usernameController = TextEditingController(text: user?.username ?? '');
    _bioController = TextEditingController(text: user?.bio ?? '');
    _originalUsername = user?.username ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _onUsernameChanged(String value) async {
    final clean = value.trim().toLowerCase().replaceAll(' ', '');

    // Same as original: no check needed
    if (clean == _originalUsername) {
      setState(() {
        _usernameAvailable = null;
        _isCheckingUsername = false;
      });
      return;
    }

    if (clean.length < 3) {
      setState(() {
        _usernameAvailable = null;
        _isCheckingUsername = false;
      });
      return;
    }

    setState(() => _isCheckingUsername = true);
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;
    if (_usernameController.text.trim().toLowerCase() != clean) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final available = await authProvider.isUsernameAvailable(clean);

    if (!mounted) return;
    setState(() {
      _usernameAvailable = available;
      _isCheckingUsername = false;
    });
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      setState(() => _newImageBytes = bytes);
    }
  }

  Future<String?> _uploadImage(Uint8List bytes) async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return null;
      final ref = FirebaseStorage.instance.ref().child('profile_images/$uid.jpg');
      final upload = await ref.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      return await upload.ref.getDownloadURL();
    } catch (e) {
      debugPrint('Error uploading profile image: $e');
      return null;
    }
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final username = _usernameController.text.trim().toLowerCase().replaceAll(' ', '');
    final bio = _bioController.text.trim();

    if (name.isEmpty) {
      setState(() => _errorMessage = 'Display name cannot be empty.');
      return;
    }
    if (username.length < 3) {
      setState(() => _errorMessage = 'Username must be at least 3 characters.');
      return;
    }
    if (_usernameAvailable == false) {
      setState(() => _errorMessage = 'This username is already taken.');
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = '';
    });

    try {
      String? imageUrl;
      if (_newImageBytes != null) {
        imageUrl = await _uploadImage(_newImageBytes!);
      }

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final success = await authProvider.updateProfile(
        name: name,
        username: username,
        bio: bio.isEmpty ? null : bio,
        profileImageUrl: imageUrl,
      );

      if (!mounted) return;
      if (success) {
        Navigator.pop(context);
      } else {
        setState(() {
          _isSaving = false;
          _errorMessage = 'Failed to save. Please try again.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _errorMessage = 'Error: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUserModel;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        forceMaterialTransparency: true,
        elevation: 0,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Cancel', style: TextStyle(color: textTheme.bodyLarge?.color)),
        ),
        leadingWidth: 80,
        title: Text(
          'Edit Profile',
          style: TextStyle(
            color: textTheme.bodyLarge?.color,
            fontWeight: FontWeight.bold,
            fontSize: 17,
          ),
        ),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _save,
            child: _isSaving
                ? const CupertinoActivityIndicator()
                : Text(
                    'Save',
                    style: TextStyle(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Column(
          children: [
            // Avatar picker
            Center(
              child: GestureDetector(
                onTap: _pickImage,
                child: Stack(
                  children: [
                    _newImageBytes != null
                        ? CircleAvatar(
                            radius: 52,
                            backgroundColor: colorScheme.secondary,
                            backgroundImage: MemoryImage(_newImageBytes!),
                          )
                        : SafeNetworkAvatar(
                            imageUrl: user?.profileImageUrl,
                            radius: 52,
                            backgroundColor: colorScheme.secondary,
                            fallback: Icon(
                              Icons.person_rounded,
                              size: 52,
                              color: colorScheme.primary.withValues(alpha: 0.5),
                            ),
                          ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: colorScheme.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Theme.of(context).scaffoldBackgroundColor,
                            width: 2,
                          ),
                        ),
                        child: const Icon(CupertinoIcons.camera_fill, size: 14, color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _pickImage,
              child: Text('Change photo', style: TextStyle(color: colorScheme.primary)),
            ),
            const SizedBox(height: 20),

            // Fields
            _FieldSection(
              children: [
                _EditField(
                  label: 'Name',
                  controller: _nameController,
                  hint: 'Your display name',
                  textCapitalization: TextCapitalization.words,
                ),
                const Divider(height: 1, indent: 16),
                _EditFieldWithSuffix(
                  label: 'Username',
                  controller: _usernameController,
                  hint: 'your_handle',
                  prefix: Text(
                    '@',
                    style: TextStyle(color: colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  onChanged: _onUsernameChanged,
                  suffix: _isCheckingUsername
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : _usernameAvailable == null
                          ? null
                          : Icon(
                              _usernameAvailable! ? CupertinoIcons.checkmark_circle_fill : CupertinoIcons.xmark_circle_fill,
                              color: _usernameAvailable! ? Colors.green : Colors.red,
                              size: 18,
                            ),
                ),
                const Divider(height: 1, indent: 16),
                _EditField(
                  label: 'Bio',
                  controller: _bioController,
                  hint: 'Tell something about yourself…',
                  maxLines: 3,
                ),
              ],
            ),

            if (_errorMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  _errorMessage,
                  style: const TextStyle(color: Colors.red, fontSize: 13),
                ),
              ),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

// ─── Shared UI Widgets ────────────────────────────────────────────────────────

class _FieldSection extends StatelessWidget {
  final List<Widget> children;
  const _FieldSection({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(children: children),
    );
  }
}

class _EditField extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final TextCapitalization textCapitalization;

  const _EditField({
    required this.label,
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.textCapitalization = TextCapitalization.none,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        crossAxisAlignment: maxLines > 1 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 80,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                label,
                style: TextStyle(
                  color: textTheme.bodySmall?.color,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: controller,
              maxLines: maxLines,
              textCapitalization: textCapitalization,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: textTheme.bodySmall?.color?.withValues(alpha: 0.5)),
                border: InputBorder.none,
              ),
              style: TextStyle(color: textTheme.bodyLarge?.color, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

class _EditFieldWithSuffix extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final Widget? prefix;
  final Widget? suffix;
  final void Function(String)? onChanged;

  const _EditFieldWithSuffix({
    required this.label,
    required this.controller,
    required this.hint,
    this.prefix,
    this.suffix,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: textTheme.bodySmall?.color, fontSize: 14),
            ),
          ),
          if (prefix != null) ...[
            prefix!,
            const SizedBox(width: 4),
          ],
          Expanded(
            child: TextField(
              controller: controller,
              autocorrect: false,
              onChanged: onChanged,
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(color: textTheme.bodySmall?.color?.withValues(alpha: 0.5)),
                border: InputBorder.none,
              ),
              style: TextStyle(color: textTheme.bodyLarge?.color, fontSize: 15),
            ),
          ),
          if (suffix != null) suffix!,
        ],
      ),
    );
  }
}
