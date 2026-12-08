
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../theme/app_theme_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final FirebaseFirestore firestore = FirebaseFirestore.instance;
  final FirebaseAuth auth = FirebaseAuth.instance;

  String userName = '';
  String email = '';
  String phone = '';

  String businessName = 'My Business';
  String businessEmail = '';

  bool emailNotifications = true;
  bool taskReminders = true;
  bool leadNotifications = false;

  String selectedTheme = 'Light';

  bool isLoading = true;

  String get uid => auth.currentUser!.uid;

  DocumentReference<Map<String, dynamic>> get profileRef =>
      firestore
          .collection('users')
          .doc(uid)
          .collection('profile')
          .doc('details');

  DocumentReference<Map<String, dynamic>> get businessRef =>
      firestore
          .collection('users')
          .doc(uid)
          .collection('business')
          .doc('details');

  DocumentReference<Map<String, dynamic>> get preferencesRef =>
      firestore
          .collection('users')
          .doc(uid)
          .collection('settings')
          .doc('preferences');

  // MATCH THE CUSTOMERS SCREEN THEME

  bool get isDark =>
      Theme.of(context).brightness == Brightness.dark;

  Color get pageBackground =>
      Theme.of(context).scaffoldBackgroundColor;

  Color get cardBackground =>
      Theme.of(context).colorScheme.surfaceContainerHighest;

  Color get primaryText =>
      Theme.of(context).colorScheme.onSurface;

  Color get secondaryText =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  Color get borderColor =>
      Theme.of(context).colorScheme.outlineVariant;

  Color get accentColor =>
      Theme.of(context).colorScheme.primary;

  static const Color emerald = Color(0xFF00C853);

  @override
  void initState() {
    super.initState();
    loadSettings();
  }

  // LOAD SETTINGS FOR THE CURRENTLY SIGNED-IN USER

  Future<void> loadSettings() async {
    try {
      final currentUser = auth.currentUser;

      if (currentUser == null) {
        if (mounted) {
          setState(() => isLoading = false);
        }
        return;
      }

      final results = await Future.wait([
        profileRef.get(),
        businessRef.get(),
        preferencesRef.get(),
      ]);

      final profileData =
          results[0].data() ?? <String, dynamic>{};

      final businessData =
          results[1].data() ?? <String, dynamic>{};

      final preferenceData =
          results[2].data() ?? <String, dynamic>{};

      if (!mounted) return;

      final savedDarkMode = preferenceData['darkModeEnabled'];

      final loadedTheme = savedDarkMode is bool
          ? (savedDarkMode ? 'Dark' : 'Light')
          : (preferenceData['theme'] as String? ?? 'Light');

      final validTheme =
          loadedTheme == 'Dark' ? 'Dark' : 'Light';

      setState(() {
        final savedName = profileData['name'] as String?;

        if (savedName != null && savedName.trim().isNotEmpty) {
          userName = savedName.trim();
        } else if (currentUser.displayName != null &&
            currentUser.displayName!.trim().isNotEmpty) {
          userName = currentUser.displayName!.trim();
        } else {
          userName =
              currentUser.email?.split('@').first ?? 'User';
        }

        // Always display the currently authenticated email.
        email = currentUser.email ?? '';

        phone = profileData['phone'] as String? ?? '';

        businessName =
            businessData['name'] as String? ?? 'My Business';

        businessEmail =
            businessData['email'] as String? ?? '';

        emailNotifications =
            preferenceData['emailNotifications'] as bool? ?? true;

        taskReminders =
            preferenceData['taskReminders'] as bool? ?? true;

        leadNotifications =
            preferenceData['leadNotifications'] as bool? ?? false;

        selectedTheme = validTheme;

        isLoading = false;
      });

      // Synchronize the application theme with the saved preference.
      AppThemeController.setThemeMode(
        validTheme == 'Dark'
            ? ThemeMode.dark
            : ThemeMode.light,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
      });

      showMessage('Unable to load settings: $e');
    }
  }

  // DISPLAY MESSAGE

  void showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // TEMPORARY: GENERATE A FRESH FIREBASE ID TOKEN FOR POSTMAN

  Future<void> generateFirebaseToken() async {
    try {
      final currentUser = auth.currentUser;

      if (currentUser == null) {
        showMessage('Please sign in first.');
        return;
      }

      final token = await currentUser.getIdToken(true);

      if (token == null || token.isEmpty) {
        showMessage('Unable to generate Firebase token.');
        return;
      }

      debugPrint('========== FRESH FIREBASE ID TOKEN ==========');
      debugPrint(token);
      debugPrint('==============================================');

      showMessage(
        'Fresh Firebase token generated. Check Debug Console.',
      );
    } catch (e) {
      showMessage('Token generation failed: $e');
    }
  }

  // SAVE PROFILE FOR CURRENT USER

  Future<void> saveProfile(
    String name,
    String emailAddress,
    String phoneNumber,
  ) async {
    try {
      final currentUser = auth.currentUser;

      if (currentUser == null) {
        showMessage('Please sign in again.');
        return;
      }

      await profileRef.set({
        'name': name,
        'email': currentUser.email ?? emailAddress,
        'phone': phoneNumber,
        'uid': currentUser.uid,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      await currentUser.updateDisplayName(name);

      if (!mounted) return;

      setState(() {
        userName = name;
        email = currentUser.email ?? emailAddress;
        phone = phoneNumber;
      });

      showMessage('Profile updated successfully.');
    } catch (e) {
      showMessage('Unable to save profile: $e');
    }
  }

  // SAVE BUSINESS INFORMATION FOR CURRENT USER

  Future<void> saveBusiness(
    String name,
    String emailAddress,
  ) async {
    try {
      await businessRef.set({
        'name': name,
        'email': emailAddress,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      setState(() {
        businessName = name;
        businessEmail = emailAddress;
      });

      showMessage('Business information saved.');
    } catch (e) {
      showMessage('Unable to save business information: $e');
    }
  }

  // SAVE NOTIFICATION AND THEME PREFERENCES
  // Updates the theme immediately and saves the preferences
  // in the current user's Firestore document.

  Future<void> savePreferences({
    bool? emailValue,
    bool? taskValue,
    bool? leadValue,
    String? themeValue,
  }) async {
    final oldEmail = emailNotifications;
    final oldTask = taskReminders;
    final oldLead = leadNotifications;
    final oldTheme = selectedTheme;

    final previousThemeMode = AppThemeController.themeMode.value;

    // Validate the requested theme.
    if (themeValue != null &&
        themeValue != 'Light' &&
        themeValue != 'Dark') {
      showMessage('Invalid theme selection.');
      return;
    }

    final currentUser = auth.currentUser;

    if (currentUser == null) {
      showMessage('Please sign in again.');
      return;
    }

    // Update the settings screen immediately.
    setState(() {
      if (emailValue != null) {
        emailNotifications = emailValue;
      }

      if (taskValue != null) {
        taskReminders = taskValue;
      }

      if (leadValue != null) {
        leadNotifications = leadValue;
      }

      if (themeValue != null) {
        selectedTheme = themeValue;
      }
    });

    // Apply the theme immediately throughout the application.
    if (themeValue != null) {
      AppThemeController.setThemeMode(
        themeValue == 'Dark'
            ? ThemeMode.dark
            : ThemeMode.light,
      );
    }

    try {
      await preferencesRef.set({
        'emailNotifications': emailNotifications,
        'taskReminders': taskReminders,
        'leadNotifications': leadNotifications,
        'theme': selectedTheme,
        'darkModeEnabled': selectedTheme == 'Dark',
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (!mounted) return;

      if (themeValue != null) {
        showMessage('$themeValue Mode enabled successfully.');
      }
    } catch (e) {
      if (!mounted) return;

      // Restore previous notification and theme preferences.
      setState(() {
        emailNotifications = oldEmail;
        taskReminders = oldTask;
        leadNotifications = oldLead;
        selectedTheme = oldTheme;
      });

      // Restore the previous application theme.
      if (themeValue != null) {
        AppThemeController.setThemeMode(previousThemeMode);
      }

      showMessage('Unable to save preferences: $e');
    }
  }

  // EDIT PROFILE DIALOG

  void showProfileDialog() {
    final nameController =
        TextEditingController(text: userName);

    final emailController =
        TextEditingController(text: email);

    final phoneController =
        TextEditingController(text: phone);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: cardBackground,
        title: Text(
          'Edit Profile',
          style: TextStyle(color: primaryText),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: TextStyle(color: primaryText),
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(color: primaryText),
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: phoneController,
                keyboardType: TextInputType.phone,
                style: TextStyle(color: primaryText),
                decoration: const InputDecoration(
                  labelText: 'Phone Number',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final emailAddress =
                  emailController.text.trim();
              final phoneNumber =
                  phoneController.text.trim();

              if (name.isEmpty || emailAddress.isEmpty) {
                showMessage('Name and email are required.');
                return;
              }

              if (!emailAddress.contains('@')) {
                showMessage('Enter a valid email address.');
                return;
              }

              Navigator.pop(dialogContext);

              await saveProfile(
                name,
                emailAddress,
                phoneNumber,
              );
            },
            child: const Text('Save Changes'),
          ),
        ],
      ),
    ).then((_) {
      nameController.dispose();
      emailController.dispose();
      phoneController.dispose();
    });
  }

  // EDIT BUSINESS DIALOG

  void showBusinessDialog() {
    final nameController =
        TextEditingController(text: businessName);

    final emailController =
        TextEditingController(text: businessEmail);

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: cardBackground,
        title: Text(
          'Business Information',
          style: TextStyle(color: primaryText),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                style: TextStyle(color: primaryText),
                decoration: const InputDecoration(
                  labelText: 'Business Name',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 15),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(color: primaryText),
                decoration: const InputDecoration(
                  labelText: 'Business Email',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text.trim();
              final emailAddress =
                  emailController.text.trim();

              if (name.isEmpty) {
                showMessage('Business name is required.');
                return;
              }

              Navigator.pop(dialogContext);

              await saveBusiness(name, emailAddress);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ).then((_) {
      nameController.dispose();
      emailController.dispose();
    });
  }

  // SECTION TITLE

  Widget sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(
        top: 23,
        bottom: 12,
      ),
      child: Text(
        title,
        style: TextStyle(
          color: primaryText,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // SETTINGS CARD - MATCH CUSTOMERS CARD STYLE

  Widget settingsCard({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: borderColor.withValues(alpha: 0.65),
        ),
      ),
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  // INFORMATION ROW

  Widget informationRow(
    IconData icon,
    String title,
    String subtitle,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: emerald.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: accentColor,
              size: 20,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: primaryText,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle.isEmpty ? 'Not provided' : subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // NOTIFICATION SWITCH

  Widget notificationSwitch(
    String title,
    String subtitle,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      activeThumbColor: accentColor,
      title: Text(
        title,
        style: TextStyle(
          color: primaryText,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(
          color: secondaryText,
          fontSize: 12,
        ),
      ),
      value: value,
      onChanged: onChanged,
    );
  }

  // MAIN SCREEN

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (auth.currentUser == null) {
      return Center(
        child: Text(
          'Please log in to view settings.',
          style: TextStyle(color: primaryText),
        ),
      );
    }

    return Container(
      color: pageBackground,
      child: RefreshIndicator(
        color: emerald,
        onRefresh: loadSettings,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 25),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Settings',
                style: TextStyle(
                  color: primaryText,
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                'Manage your profile, business and application preferences.',
                style: TextStyle(
                  color: secondaryText,
                  fontSize: 13,
                ),
              ),

              // PROFILE SETTINGS

              sectionTitle('Profile Settings'),

              settingsCard(
                child: Column(
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final compact =
                            constraints.maxWidth < 340;

                        final avatar = CircleAvatar(
                          radius: 25,
                          backgroundColor:
                              emerald.withValues(alpha: 0.13),
                          child: Icon(
                            Icons.person,
                            size: 27,
                            color: accentColor,
                          ),
                        );

                        final details = Expanded(
                          child: Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Text(
                                userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: primaryText,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                email,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: secondaryText,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );

                        final editButton = OutlinedButton.icon(
                          onPressed: showProfileDialog,
                          icon: const Icon(
                            Icons.edit,
                            size: 15,
                          ),
                          label: const Text('Edit'),
                        );

                        if (compact) {
                          return Column(
                            crossAxisAlignment:
                                CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  avatar,
                                  const SizedBox(width: 12),
                                  details,
                                ],
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerRight,
                                child: editButton,
                              ),
                            ],
                          );
                        }

                        return Row(
                          children: [
                            avatar,
                            const SizedBox(width: 12),
                            details,
                            const SizedBox(width: 5),
                            editButton,
                          ],
                        );
                      },
                    ),

                    Divider(
                      height: 28,
                      color: borderColor,
                    ),

                    informationRow(
                      Icons.phone,
                      'Phone Number',
                      phone,
                    ),

                    informationRow(
                      Icons.email,
                      'Email Address',
                      email,
                    ),
                  ],
                ),
              ),

              // BUSINESS INFORMATION

              sectionTitle('Business Information'),

              settingsCard(
                child: Column(
                  children: [
                    informationRow(
                      Icons.business,
                      'Business Name',
                      businessName,
                    ),

                    informationRow(
                      Icons.alternate_email,
                      'Business Email',
                      businessEmail,
                    ),

                    const SizedBox(height: 10),

                    Align(
                      alignment: Alignment.centerRight,
                      child: OutlinedButton.icon(
                        onPressed: showBusinessDialog,
                        icon: const Icon(
                          Icons.edit,
                          size: 15,
                        ),
                        label: const Text(
                          'Edit Business Details',
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // NOTIFICATION PREFERENCES

              sectionTitle('Notification Preferences'),

              settingsCard(
                child: Column(
                  children: [
                    notificationSwitch(
                      'Email Notifications',
                      'Receive updates through email.',
                      emailNotifications,
                      (value) {
                        savePreferences(emailValue: value);
                      },
                    ),

                    Divider(color: borderColor),

                    notificationSwitch(
                      'Task Reminders',
                      'Get reminders about pending tasks.',
                      taskReminders,
                      (value) {
                        savePreferences(taskValue: value);
                      },
                    ),

                    Divider(color: borderColor),

                    notificationSwitch(
                      'Lead Notifications',
                      'Receive alerts about new leads.',
                      leadNotifications,
                      (value) {
                        savePreferences(leadValue: value);
                      },
                    ),
                  ],
                ),
              ),

              // APPEARANCE

              sectionTitle('Appearance'),

              settingsCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose Application Theme',
                      style: TextStyle(
                        color: primaryText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 8),

                    RadioGroup<String>(
                      groupValue: selectedTheme,
                      onChanged: (value) {
                        if (value != null) {
                          savePreferences(
                            themeValue: value,
                          );
                        }
                      },
                      child: Column(
                        children: [
                          RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            value: 'Light',
                            title: Text(
                              'Light Mode',
                              style: TextStyle(
                                color: primaryText,
                              ),
                            ),
                            secondary: Icon(
                              Icons.light_mode,
                              color: accentColor,
                            ),
                          ),

                          RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            value: 'Dark',
                            title: Text(
                              'Dark Mode',
                              style: TextStyle(
                                color: primaryText,
                              ),
                            ),
                            secondary: Icon(
                              Icons.dark_mode,
                              color: accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ACCOUNT SETTINGS

              sectionTitle('Account Settings'),

              settingsCard(
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.lock_outline,
                        color: accentColor,
                      ),
                      title: Text(
                        'Change Password',
                        style: TextStyle(
                          color: primaryText,
                        ),
                      ),
                      subtitle: Text(
                        'Send a password reset link to your email.',
                        style: TextStyle(
                          color: secondaryText,
                          fontSize: 12,
                        ),
                      ),
                      trailing: Icon(
                        Icons.arrow_forward_ios,
                        size: 15,
                        color: secondaryText,
                      ),
                      onTap: () async {
                        final currentEmail =
                            auth.currentUser?.email;

                        if (currentEmail == null) {
                          showMessage(
                            'No authenticated email found.',
                          );
                          return;
                        }

                        try {
                          await auth.sendPasswordResetEmail(
                            email: currentEmail,
                          );

                          showMessage(
                            'Password reset link sent to $currentEmail.',
                          );
                        } catch (e) {
                          showMessage(
                            'Unable to send reset email: $e',
                          );
                        }
                      },
                    ),

                    Divider(color: borderColor),

                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.logout,
                        color: Colors.red,
                      ),
                      title: const Text(
                        'Logout',
                        style: TextStyle(
                          color: Colors.red,
                        ),
                      ),
                      subtitle: Text(
                        'Sign out of your account.',
                        style: TextStyle(
                          color: secondaryText,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () async {
                        try {
                          await auth.signOut();
                        } catch (e) {
                          showMessage(
                            'Unable to log out: $e',
                          );
                        }
                      },
                    ),
                  ],
                ),
              ),

              // TEMPORARY FIREBASE TOKEN TESTING

              sectionTitle('Developer Testing'),

              settingsCard(
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.vpn_key,
                    color: accentColor,
                  ),
                  title: Text(
                    'Generate Firebase ID Token',
                    style: TextStyle(
                      color: primaryText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: Text(
                    'Generate a fresh token for Postman API testing.',
                    style: TextStyle(
                      color: secondaryText,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Icon(
                    Icons.arrow_forward_ios,
                    size: 15,
                    color: secondaryText,
                  ),
                  onTap: generateFirebaseToken,
                ),
              ),

              // ABOUT APPLICATION

              sectionTitle('About Application'),

              settingsCard(
                child: Column(
                  children: [
                    informationRow(
                      Icons.apps,
                      'Application Name',
                      'Business CRM',
                    ),

                    informationRow(
                      Icons.info_outline,
                      'Version',
                      '1.0.0',
                    ),

                    informationRow(
                      Icons.developer_mode,
                      'Developed Using',
                      'Flutter & Dart',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 25),

              Center(
                child: Text(
                  'Business CRM © 2026',
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 12,
                  ),
                ),
              ),

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
