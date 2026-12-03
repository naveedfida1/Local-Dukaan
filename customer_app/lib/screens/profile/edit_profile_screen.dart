import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../providers/auth_provider.dart';
import '../../providers/location_provider.dart';
import '../../widgets/custom_button.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _areaController;
  late final TextEditingController _addressController;

  XFile? _selectedAvatarFile;
  Uint8List? _selectedAvatarBytes;
  double? _selectedLat;
  double? _selectedLng;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthProvider>().user;
    final location = context.read<LocationProvider>();

    _nameController = TextEditingController(
      text: user?.name ?? 'Muhammad Ali',
    );
    _emailController = TextEditingController(
      text: user?.email ?? '',
    );
    _areaController = TextEditingController(
      text: (user != null && user.area.isNotEmpty)
          ? user.area
          : location.currentArea,
    );
    _addressController = TextEditingController(
      text: (user != null && user.address.isNotEmpty)
          ? user.address
          : location.currentAddress,
    );
    _selectedLat = user?.latitude ?? location.latitude;
    _selectedLng = user?.longitude ?? location.longitude;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _areaController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 720,
        maxHeight: 720,
        imageQuality: 85,
      );
      if (picked != null) {
        final bytes = await picked.readAsBytes();
        if (!mounted) return;
        setState(() {
          _selectedAvatarFile = picked;
          _selectedAvatarBytes = bytes;
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not pick image: $e'),
        ),
      );
    }
  }

  void _showImageSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Update Profile Photo',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 14),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primaryGreen,
                ),
                title: const Text('Choose from Gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAvatar(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.accentOrange,
                ),
                title: const Text('Take a Photo'),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAvatar(ImageSource.camera);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    final auth = context.read<AuthProvider>();
    final location = context.read<LocationProvider>();

    final area = _areaController.text.trim();
    final address = _addressController.text.trim();

    final ok = await auth.updateProfile(
      name: _nameController.text,
      email: _emailController.text,
      address: address,
      area: area,
      avatarFile: _selectedAvatarFile,
    );

    if (!mounted) return;

    if (ok) {
      await location.setManualLocation(
        area: area,
        fullAddress: address,
        latitude: _selectedLat ?? location.latitude,
        longitude: _selectedLng ?? location.longitude,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully.'),
          backgroundColor: AppColors.primaryGreen,
        ),
      );
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            auth.errorMessage ?? 'Unable to update profile right now.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Edit Profile'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Avatar Upload Header
              Center(
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Hero(
                          tag: 'profile_avatar',
                          child: _EditableAvatar(
                            pickedBytes: _selectedAvatarBytes,
                            avatarUrl: user?.avatarUrl,
                            initials: user?.initials ?? 'LD',
                          ),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: InkWell(
                            onTap: _showImageSourceSheet,
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: AppColors.accentOrange,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white,
                                  width: 2.5,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(alpha: 0.16),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.camera_alt_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: _showImageSourceSheet,
                      child: const Text('Change Profile Photo'),
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 300.ms).scale(
                    begin: const Offset(0.95, 0.95),
                    end: const Offset(1, 1),
                  ),

              const SizedBox(height: 16),

              // Verified Phone Display
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.primaryGreenSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.primaryGreen.withValues(alpha: 0.25),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.verified_user_rounded,
                      color: AppColors.primaryGreen,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Verified Mobile Number',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.primaryGreenDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            user?.phone ?? '+92 300 1234567',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 70.ms),

              const SizedBox(height: 18),

              // Name Field
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  hintText: 'e.g. Muhammad Ali',
                  prefixIcon: Icon(Icons.person_outline_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().length < 2) {
                    return 'Please enter your full name';
                  }
                  return null;
                },
              ).animate().fadeIn(delay: 110.ms).slideY(begin: 0.08, end: 0),

              const SizedBox(height: 14),

              // Email Field
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address (Optional)',
                  hintText: 'you@example.com',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) return null;
                  final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
                  if (!emailRegex.hasMatch(trimmed)) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.08, end: 0),

              const SizedBox(height: 18),

              Text(
                'Quick Select Lahore Area',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: LocationProvider.lahorePresets.map((preset) {
                  final isSelected = _areaController.text.trim().toLowerCase() ==
                      preset.area.toLowerCase();
                  return ChoiceChip(
                    label: Text(preset.area.replaceAll(', Lahore', '')),
                    selected: isSelected,
                    selectedColor: AppColors.primaryGreen,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    onSelected: (_) {
                      setState(() {
                        _areaController.text = preset.area;
                        _addressController.text = preset.fullAddress;
                        _selectedLat = preset.latitude;
                        _selectedLng = preset.longitude;
                      });
                    },
                  );
                }).toList(),
              ).animate().fadeIn(delay: 180.ms),

              const SizedBox(height: 14),

              // Area Field
              TextFormField(
                controller: _areaController,
                decoration: const InputDecoration(
                  labelText: 'Neighborhood / Area',
                  hintText: 'e.g. Gulberg III, Lahore',
                  prefixIcon: Icon(Icons.map_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your neighborhood';
                  }
                  return null;
                },
              ).animate().fadeIn(delay: 210.ms).slideY(begin: 0.08, end: 0),

              const SizedBox(height: 14),

              // Address Field
              TextFormField(
                controller: _addressController,
                maxLines: 3,
                minLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Street / House Delivery Address',
                  hintText: 'House #, Street #, Block, Landmark...',
                  prefixIcon: Icon(Icons.home_outlined),
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  if (value == null || value.trim().length < 6) {
                    return 'Please enter your complete street address';
                  }
                  return null;
                },
              ).animate().fadeIn(delay: 250.ms).slideY(begin: 0.08, end: 0),

              const SizedBox(height: 26),

              CustomButton(
                label: 'Save Profile Changes',
                icon: Icons.check_circle_outline_rounded,
                useGradient: true,
                isLoading: auth.isLoading,
                onPressed: _saveProfile,
              ).animate().fadeIn(delay: 290.ms),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditableAvatar extends StatelessWidget {
  final Uint8List? pickedBytes;
  final String? avatarUrl;
  final String initials;

  const _EditableAvatar({
    required this.pickedBytes,
    required this.avatarUrl,
    required this.initials,
  });

  @override
  Widget build(BuildContext context) {
    const double size = 104;
    Widget content;

    final rawUrl = avatarUrl?.trim() ?? '';
    final dataUri = rawUrl.startsWith('data:image')
        ? Uri.tryParse(rawUrl)?.data
        : null;

    if (pickedBytes != null) {
      content = Image.memory(
        pickedBytes!,
        width: size,
        height: size,
        fit: BoxFit.cover,
      );
    } else if (rawUrl.startsWith('http')) {
      content = CachedNetworkImage(
        imageUrl: rawUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorWidget: (_, _, _) => _fallbackInitials(size),
      );
    } else if (dataUri != null) {
      content = Image.memory(
        dataUri.contentAsBytes(),
        width: size,
        height: size,
        fit: BoxFit.cover,
      );
    } else {
      content = _fallbackInitials(size);
    }

    return Container(
      width: size + 8,
      height: size + 8,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primaryGreenSurface,
        border: Border.all(
          color: AppColors.primaryGreen.withValues(alpha: 0.35),
          width: 2,
        ),
      ),
      child: ClipOval(child: content),
    );
  }

  Widget _fallbackInitials(double size) {
    return Container(
      width: size,
      height: size,
      color: AppColors.primaryGreen,
      alignment: Alignment.center,
      child: Text(
        initials,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 32,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
