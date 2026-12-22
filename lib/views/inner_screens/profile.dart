import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:blyft/controller/cubit/theme/theme_cubit.dart';
import 'package:blyft/controller/cubit/user_profile/user_profile_cubit.dart';
import 'package:blyft/controller/cubit/user_profile/user_profile_state.dart';
import 'package:blyft/views/auth/auth_palette.dart';
import 'package:blyft/views/common_widgets/app_sheet.dart';
import 'package:blyft/views/common_widgets/onboarding_kit.dart';
import 'package:blyft/views/common_widgets/particle_backdrop.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:blyft/l10n/app_localizations.dart';
import 'package:blyft/views/common_widgets/user_initials.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();
  File? _selectedImage;
  bool _isNameEditing = false;
  String _originalName = '';

  @override
  void initState() {
    super.initState();
    context.read<UserProfileCubit>().loadUserProfile();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _saveProfile() {
    final userProfileCubit = context.read<UserProfileCubit>();

    // Create a map of only changed fields
    Map<String, dynamic> changedFields = {};

    // Check if name has changed
    if (_nameController.text.trim() != _originalName) {
      changedFields['displayName'] = _nameController.text.trim();
    }

    // Check if image has changed
    if (_selectedImage != null) {
      changedFields['profileImage'] = _selectedImage;
    }

    // Only proceed if there are changes
    if (changedFields.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.noChangesToSave)),
      );
      return;
    }

    // Use the existing updateProfilePartial method which already handles this correctly
    userProfileCubit
        .updateProfilePartial(changedFields)
        .then((_) {
          if (!mounted) return;

          // Update original values after successful save
          setState(() {
            _originalName = _nameController.text.trim();
            _selectedImage = null; // Reset selected image after save
          });

          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.profileUpdatedSuccessfully,
              ),
            ),
          );
        })
        .catchError((error) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${AppLocalizations.of(context)!.error} updating profile: $error',
              ),
            ),
          );
        });
  }

  // UPDATED HELPER METHOD FOR CROPPING
  Future<File?> _cropImage(File imageFile) async {
    final theme = Theme.of(context);
    final currentTheme = context.read<ThemeCubit>().currentTheme;

    // Save the original status bar style
    final originalSystemUiOverlayStyle = SystemChrome.latestStyle;

    try {
      // Set the status bar style for the cropper
      // This makes the status bar opaque and sets its color.
      SystemChrome.setSystemUIOverlayStyle(
        SystemUiOverlayStyle(
          statusBarColor:
              currentTheme.primaryColor, // Matches the toolbar color
          statusBarIconBrightness:
              Brightness.light, // For light text/icons on a dark background
          statusBarBrightness: Brightness.dark, // For iOS
        ),
      );

      CroppedFile? croppedFile = await ImageCropper().cropImage(
        sourcePath: imageFile.path,
        compressQuality: 85,
        uiSettings: [
          AndroidUiSettings(
            toolbarTitle: AppLocalizations.of(context)!.editProfile,
            toolbarColor: currentTheme.primaryColor,
            toolbarWidgetColor: theme.colorScheme.onPrimary,
            initAspectRatio: CropAspectRatioPreset.square,
            lockAspectRatio: true,
            hideBottomControls: false,
            cropStyle: CropStyle.circle,
          ),
          IOSUiSettings(
            title: AppLocalizations.of(context)!.editProfile,
            aspectRatioLockEnabled: true,
            aspectRatioPickerButtonHidden: true,
            resetAspectRatioEnabled: false,
            cropStyle: CropStyle.circle,
          ),
        ],
      );

      if (croppedFile != null) {
        return File(croppedFile.path);
      }
      return null;
    } finally {
      // IMPORTANT: Restore the original status bar style when the cropper is closed
      if (originalSystemUiOverlayStyle != null) {
        SystemChrome.setSystemUIOverlayStyle(originalSystemUiOverlayStyle);
      }
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        // New step: Crop the image
        final croppedImage = await _cropImage(File(image.path));
        if (!mounted) return;

        // Only update state if cropping was successful (not cancelled)
        if (croppedImage != null) {
          setState(() {
            _selectedImage = croppedImage;
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.of(context)!.failedToPickImage}: $e',
          ),
        ),
      );
    }
  }

  Future<void> _pickImageFromCamera() async {
    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        // New step: Crop the image
        final croppedImage = await _cropImage(File(image.path));
        if (!mounted) return;

        // Only update state if cropping was successful (not cancelled)
        if (croppedImage != null) {
          setState(() {
            _selectedImage = croppedImage;
          });
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${AppLocalizations.of(context)!.failedToTakePhoto}: $e',
          ),
        ),
      );
    }
  }

  void _showImageOptions() {
    final l10n = AppLocalizations.of(context)!;
    final state = context.read<UserProfileCubit>().state;
    final removable =
        _selectedImage != null || _hasProfileImage(state, state.user);
    showAppSheet<void>(
      context: context,
      title: l10n.editProfile,
      options: [
        SheetOption(
          icon: Icons.photo_camera_outlined,
          label: l10n.takePhoto,
          onTap: () {
            Navigator.pop(context);
            _pickImageFromCamera();
          },
        ),
        SheetOption(
          icon: Icons.photo_library_outlined,
          label: l10n.chooseFromGallery,
          onTap: () {
            Navigator.pop(context);
            _pickImageFromGallery();
          },
        ),
        if (removable)
          SheetOption(
            icon: Icons.delete_outline_rounded,
            label: l10n.removePhoto,
            onTap: () {
              Navigator.pop(context);
              _removeProfilePhoto();
            },
          ),
      ],
    );
  }

  void _removeProfilePhoto() async {
    // Immediately clear the selected image for instant UI update
    setState(() {
      _selectedImage = null;
    });

    try {
      final userProfileCubit = context.read<UserProfileCubit>();
      await userProfileCubit.removeProfileImage();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLocalizations.of(context)!.profilePhotoRemovedSuccessfully,
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${AppLocalizations.of(context)!.errorRemovingPhoto}: $error',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = AuthPalette.of(context);
    final l10n = AppLocalizations.of(context)!;

    return BlocConsumer<UserProfileCubit, UserProfileState>(
      listener: (context, state) {
        if (state.status == UserProfileStatus.loaded && state.user != null) {
          // Only update controllers if they're empty or different
          if (_nameController.text != state.user!.displayName) {
            _nameController.text = state.user!.displayName;
          }
          if (_emailController.text != state.user!.email) {
            _emailController.text = state.user!.email;
          }
          _originalName = state.user!.displayName;
        }
      },
      builder: (context, state) {
        final user = state.user;
        return Scaffold(
          backgroundColor: p.bgStart,
          body: OnboardingBackground(
            child: Stack(
              children: [
                const ParticleBackdrop(height: 300),
                SafeArea(
                  child: Column(
                    children: [
                      Expanded(
                        child:
                            state.status == UserProfileStatus.error
                                ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24),
                                    child: Text(
                                      '${l10n.error}: ${state.errorMessage}',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(color: p.text),
                                    ),
                                  ),
                                )
                                : ListView(
                                  physics: const BouncingScrollPhysics(),
                                  padding: const EdgeInsets.fromLTRB(
                                    20,
                                    16,
                                    20,
                                    32,
                                  ),
                                  children: [
                                    Stack(
                                      children: [
                                        Center(
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              top: 8,
                                            ),
                                            child: _avatar(p, state, user),
                                          ),
                                        ),
                                        ScreenBackButton(
                                          onTap: () => Navigator.pop(context),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 28),
                                    _group(p, [
                                      _nameRow(p, l10n),
                                      _infoRow(
                                        p,
                                        icon: Icons.mail_outline_rounded,
                                        title: l10n.emailAddress,
                                        value:
                                            _emailController.text.isEmpty
                                                ? l10n.loading
                                                : _emailController.text,
                                      ),
                                    ]),
                                    const SizedBox(height: 16),
                                    _group(p, [
                                      _infoRow(
                                        p,
                                        icon: Icons.verified_user_outlined,
                                        title: l10n.emailVerified,
                                        value:
                                            user?.emailVerified == true
                                                ? l10n.yes
                                                : l10n.no,
                                      ),
                                      _infoRow(
                                        p,
                                        icon: Icons.calendar_today_outlined,
                                        title: l10n.accountCreated,
                                        value:
                                            _date(user?.createdAt) ??
                                            l10n.unknown,
                                      ),
                                      _infoRow(
                                        p,
                                        icon: Icons.update_rounded,
                                        title: l10n.lastUpdated,
                                        value:
                                            _date(user?.updatedAt) ??
                                            l10n.never,
                                      ),
                                    ]),
                                    const SizedBox(height: 28),
                                    CtaButton(
                                      label: l10n.saveChanges,
                                      onPressed:
                                          _hasChanges() ? _saveProfile : null,
                                    ),
                                  ],
                                ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String? _date(DateTime? d) =>
      d == null ? null : '${d.day}/${d.month}/${d.year}';

  Widget _avatar(AuthPalette p, UserProfileState state, user) {
    final brand = brandOf(context);
    final hasImage = _hasProfileImage(state, user);
    final loading = state.status == UserProfileStatus.loading;
    return GestureDetector(
      onTap: _showImageOptions,
      child: Stack(
        alignment: Alignment.bottomRight,
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: brand.withAlpha(140), width: 2),
            ),
            child: CircleAvatar(
              radius: 52,
              backgroundColor: hasImage ? Colors.transparent : p.tileStart,
              backgroundImage: loading ? null : _getProfileImage(state, user),
              child:
                  loading
                      ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: p.mutedText,
                        ),
                      )
                      : !hasImage
                      ? Text(
                        userInitials(user?.displayName),
                        style: TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w800,
                          color: p.text,
                        ),
                      )
                      : null,
            ),
          ),
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: brand,
              shape: BoxShape.circle,
              border: Border.all(color: p.bgStart, width: 3),
            ),
            child: const Icon(Icons.edit_rounded, size: 15, color: onBrand),
          ),
        ],
      ),
    );
  }

  bool _hasChanges() {
    // Check if name has changed
    bool nameChanged = _nameController.text.trim() != _originalName;

    // Check if image has changed (new image selected or existing image removed)
    bool imageChanged = _selectedImage != null;

    return nameChanged || imageChanged;
  }

  bool _hasProfileImage(UserProfileState state, user) {
    return _selectedImage != null ||
        state.localProfileImage != null ||
        (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty);
  }

  ImageProvider? _getProfileImage(UserProfileState state, user) {
    // Priority: selected image -> local image -> network image
    if (_selectedImage != null) {
      return FileImage(_selectedImage!);
    }
    if (state.localProfileImage != null) {
      return FileImage(state.localProfileImage!);
    }
    if (user?.profileImageUrl != null && user!.profileImageUrl!.isNotEmpty) {
      return NetworkImage(user.profileImageUrl!);
    }
    return null;
  }

  Widget _group(AuthPalette p, List<Widget> rows) {
    final children = <Widget>[];
    for (var i = 0; i < rows.length; i++) {
      if (i > 0) {
        children.add(
          Padding(
            padding: const EdgeInsets.only(left: 70),
            child: Divider(height: 1, thickness: 1, color: p.divider),
          ),
        );
      }
      children.add(rows[i]);
    }
    return Container(
      decoration: BoxDecoration(
        color: p.fieldFill,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.fieldBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }

  Widget _iconTile(IconData icon) {
    final brand = brandOf(context);
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: brand.withAlpha(31),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, size: 21, color: brand),
    );
  }

  Widget _infoRow(
    AuthPalette p, {
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _iconTile(icon),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 12.5, color: p.mutedText),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _nameRow(AuthPalette p, AppLocalizations l10n) {
    final brand = brandOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          _iconTile(Icons.person_outline_rounded),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.fullName,
                  style: TextStyle(fontSize: 12.5, color: p.mutedText),
                ),
                const SizedBox(height: 2),
                _isNameEditing
                    ? TextField(
                      controller: _nameController,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      cursorColor: brand,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(vertical: 4),
                        border: UnderlineInputBorder(
                          borderSide: BorderSide(color: p.fieldBorderFilled),
                        ),
                        enabledBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: p.fieldBorderFilled),
                        ),
                        focusedBorder: UnderlineInputBorder(
                          borderSide: BorderSide(color: brand, width: 2),
                        ),
                      ),
                    )
                    : Text(
                      _nameController.text.isEmpty
                          ? l10n.loading
                          : _nameController.text,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: p.text,
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () {
              if (_isNameEditing && _nameController.text.trim().isEmpty) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(l10n.nameCannotBeBlank)));
                return;
              }
              setState(() => _isNameEditing = !_isNameEditing);
            },
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color:
                    _isNameEditing ? brand.withAlpha(31) : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                _isNameEditing ? Icons.check_rounded : Icons.edit_outlined,
                size: 19,
                color: _isNameEditing ? brand : p.iconIdle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
