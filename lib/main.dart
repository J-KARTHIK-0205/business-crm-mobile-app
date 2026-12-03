
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

import 'firebase_options.dart';
import 'auth/auth_gate.dart';
import 'theme/app_theme_controller.dart';

import 'screens/customers_screen.dart';
import 'screens/organizations_screen.dart';
import 'screens/leads_screen.dart';
import 'screens/tasks_screen.dart';
import 'screens/reports_screen.dart';
import 'screens/settings_screen.dart';

// --------------------------------------------------
// FIREBASE INITIALIZATION
// --------------------------------------------------

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const BusinessCRM());
}

// --------------------------------------------------
// MAIN APPLICATION WITH GLOBAL THEME MANAGEMENT
// --------------------------------------------------

class BusinessCRM extends StatelessWidget {
  const BusinessCRM({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.themeMode,
      builder: (context, currentThemeMode, child) {
        return StreamBuilder<User?>(
          stream: FirebaseAuth.instance.authStateChanges(),
          builder: (context, authSnapshot) {
            final user = authSnapshot.data;

            if (user == null) {
              return _buildMaterialApp(currentThemeMode);
            }

            final preferencesRef = FirebaseFirestore.instance
                .collection('users')
                .doc(user.uid)
                .collection('settings')
                .doc('preferences');

            return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: preferencesRef.snapshots(),
              builder: (context, preferencesSnapshot) {
                ThemeMode effectiveThemeMode = currentThemeMode;

                if (preferencesSnapshot.hasData &&
                    preferencesSnapshot.data!.exists) {
                  final preferences =
                      preferencesSnapshot.data!.data() ??
                          <String, dynamic>{};

                  final savedDarkMode = preferences['darkModeEnabled'];
                  final savedTheme = preferences['theme'];

                  if (savedDarkMode is bool) {
                    effectiveThemeMode = savedDarkMode
                        ? ThemeMode.dark
                        : ThemeMode.light;
                  } else if (savedTheme is String) {
                    effectiveThemeMode = savedTheme.toLowerCase() == 'dark'
                        ? ThemeMode.dark
                        : ThemeMode.light;
                  }

                  if (AppThemeController.themeMode.value !=
                      effectiveThemeMode) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (AppThemeController.themeMode.value !=
                          effectiveThemeMode) {
                        AppThemeController.themeMode.value =
                            effectiveThemeMode;
                      }
                    });
                  }
                }

                return _buildMaterialApp(effectiveThemeMode);
              },
            );
          },
        );
      },
    );
  }

  // --------------------------------------------------
  // MATERIAL APP THEMES
  // --------------------------------------------------

  Widget _buildMaterialApp(ThemeMode themeMode) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'NEXORA',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F7FB),
        cardTheme: const CardThemeData(
          color: Colors.white,
          elevation: 1,
        ),
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF60A5FA),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF111827),
        cardTheme: const CardThemeData(
          color: Color(0xFF1F2937),
          elevation: 1,
        ),
      ),
      themeMode: themeMode,
      home: AuthGate(
        authenticatedView: const DashboardScreen(),
      ),
    );
  }
}

// --------------------------------------------------
// DASHBOARD AND NAVIGATION
// --------------------------------------------------

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int selectedIndex = 0;

  final List<String> menuTitles = [
    'Dashboard',
    'Customers',
    'Organizations',
    'Leads',
    'Tasks',
    'Reports',
    'Settings',
  ];

  final List<IconData> menuIcons = [
    Icons.dashboard,
    Icons.people,
    Icons.business,
    Icons.person_search,
    Icons.task_alt,
    Icons.bar_chart,
    Icons.settings,
  ];

  void selectPage(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  // --------------------------------------------------
  // CURRENT USER DETAILS
  // --------------------------------------------------

  User? get currentUser => FirebaseAuth.instance.currentUser;

  String get currentUserName {
    final user = currentUser;
    final name = user?.displayName?.trim() ?? '';

    if (name.isNotEmpty) {
      return name;
    }

    final email = user?.email ?? '';

    if (email.contains('@')) {
      return email.split('@').first;
    }

    return 'User';
  }

  String get currentUserEmail {
    return currentUser?.email ?? 'No email available';
  }

  String get userInitial {
    final name = currentUserName.trim();

    if (name.isNotEmpty) {
      return name.substring(0, 1).toUpperCase();
    }

    return 'U';
  }

  // --------------------------------------------------
  // PROFILE AVATAR
  // --------------------------------------------------

  Widget buildProfileAvatar(ThemeData theme, {double size = 43}) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: const Color(0xFF059669),
            shape: BoxShape.circle,
            border: Border.all(
              color: theme.colorScheme.surface,
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 7,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Text(
              userInitial,
              style: TextStyle(
                color: Colors.white,
                fontSize: size * 0.46,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        Positioned(
          right: 0,
          bottom: 0,
          child: Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: const Color(0xFF16C784),
              shape: BoxShape.circle,
              border: Border.all(
                color: theme.colorScheme.surface,
                width: 2,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // PROFILE INFORMATION DIALOG
  // --------------------------------------------------

  void _openMyProfile() {
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: theme.colorScheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              buildProfileAvatar(theme, size: 65),
              const SizedBox(height: 16),
              Text(
                currentUserName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                currentUserEmail,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 18),
              const Divider(),
              const SizedBox(height: 8),
              Row(
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text('Authenticated Firebase account'),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // HELP AND SUPPORT
  // --------------------------------------------------

  void _openHelpSupport() {
    showDialog(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Row(
            children: [
              Icon(Icons.help_outline),
              SizedBox(width: 10),
              Text('Help & Support'),
            ],
          ),
          content: const Text(
            'Need assistance using NEXORA Business CRM? '
            'Please contact your application administrator '
            'for support.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  // --------------------------------------------------
  // LOGOUT
  // --------------------------------------------------

  Future<void> _logout() async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Logout'),
          content: const Text(
            'Are you sure you want to logout from NEXORA?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
              ),
              child: const Text('Logout'),
            ),
          ],
        );
      },
    );

    if (shouldLogout != true) return;

    try {
      await FirebaseAuth.instance.signOut();
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Logout failed: $error'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  // --------------------------------------------------
  // PROFILE DROPDOWN MENU
  // --------------------------------------------------

  Widget buildProfileMenu(ThemeData theme) {
    return PopupMenuButton<String>(
      tooltip: 'Profile menu',
      position: PopupMenuPosition.under,
      offset: const Offset(0, 10),
      elevation: 12,
      color: theme.colorScheme.surface,
      surfaceTintColor: Colors.transparent,
      constraints: const BoxConstraints(
        minWidth: 230,
        maxWidth: 270,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      onSelected: (value) {
        switch (value) {
          case 'profile':
            _openMyProfile();
            break;
          case 'settings':
            selectPage(6);
            break;
          case 'help':
            _openHelpSupport();
            break;
          case 'logout':
            _logout();
            break;
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem<String>(
          enabled: false,
          height: 76,
          child: Row(
            children: [
              buildProfileAvatar(theme, size: 42),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentUserName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      currentUserEmail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: theme.colorScheme.onSurfaceVariant,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'profile',
          child: _profileMenuItem(
            theme,
            Icons.person_outline_rounded,
            'My Profile',
          ),
        ),
        PopupMenuItem<String>(
          value: 'settings',
          child: _profileMenuItem(
            theme,
            Icons.settings_outlined,
            'Settings',
          ),
        ),
        PopupMenuItem<String>(
          value: 'help',
          child: _profileMenuItem(
            theme,
            Icons.help_outline_rounded,
            'Help & Support',
          ),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'logout',
          child: _profileMenuItem(
            theme,
            Icons.logout_rounded,
            'Logout',
            color: const Color(0xFFDC2626),
          ),
        ),
      ],
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 5,
          vertical: 3,
        ),
        child: buildProfileAvatar(theme),
      ),
    );
  }

  Widget _profileMenuItem(
    ThemeData theme,
    IconData icon,
    String label, {
    Color? color,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          size: 19,
          color: color ?? theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(
            color: color ?? theme.colorScheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // --------------------------------------------------
  // PAGE NAVIGATION
  // --------------------------------------------------

  Widget getCurrentPage() {
    switch (selectedIndex) {
      case 0:
        return const DashboardOverview();
      case 1:
        return const CustomersScreen();
      case 2:
        return const OrganizationsScreen();
      case 3:
        return const LeadsScreen();
      case 4:
        return const TasksScreen();
      case 5:
        return const ReportsScreen();
      case 6:
        return const SettingsScreen();
      default:
        return const Center(
          child: Text('Page Not Found'),
        );
    }
  }

  // --------------------------------------------------
  // SIDEBAR MENU
  // --------------------------------------------------

  Widget buildMenu(bool closeDrawer) {
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;

    return Column(
      children: [
        const SizedBox(height: 25),
        Text(
          'MAIN MENU',
          style: TextStyle(
            color: theme.colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 20),
        for (int i = 0; i < menuTitles.length; i++)
          Material(
            color: Colors.transparent,
            child: ListTile(
              leading: Icon(
                menuIcons[i],
                color: selectedIndex == i
                    ? primaryColor
                    : theme.colorScheme.onSurfaceVariant,
              ),
              title: Text(
                menuTitles[i],
                style: TextStyle(
                  color: selectedIndex == i
                      ? primaryColor
                      : theme.colorScheme.onSurface,
                  fontWeight: selectedIndex == i
                      ? FontWeight.bold
                      : FontWeight.normal,
                ),
              ),
              selected: selectedIndex == i,
              selectedTileColor:
                  theme.colorScheme.primaryContainer.withValues(
                alpha: 0.35,
              ),
              onTap: () {
                selectPage(i);

                if (closeDrawer) {
                  Navigator.pop(context);
                }
              },
            ),
          ),
      ],
    );
  }

  // --------------------------------------------------
  // DASHBOARD LAYOUT
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 700;

        return Scaffold(
          drawer: isWide
              ? null
              : Drawer(
                  child: SafeArea(
                    child: buildMenu(true),
                  ),
                ),
          appBar: AppBar(
            backgroundColor: theme.colorScheme.surface,
            foregroundColor: theme.colorScheme.onSurface,
            elevation: 0,
            title: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/images/nexora_logo.png',
                    width: 42,
                    height: 42,
                    fit: BoxFit.cover,
                    alignment: Alignment.centerLeft,
                    errorBuilder: (context, error, stackTrace) {
                      return const SizedBox(
                        width: 42,
                        height: 42,
                        child: Icon(
                          Icons.business_center_rounded,
                          color: Color(0xFF60A5FA),
                          size: 32,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                const Text(
                  'NEXORA',
                  style: TextStyle(
                    color: Color(0xFF60A5FA),
                    fontWeight: FontWeight.bold,
                    fontSize: 21,
                    letterSpacing: 1.2,
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('No new notifications.'),
                    ),
                  );
                },
                icon: const Icon(
                  Icons.notifications_outlined,
                ),
              ),
              const SizedBox(width: 10),
              buildProfileMenu(theme),
              const SizedBox(width: 20),
            ],
          ),
          body: Row(
            children: [
              if (isWide)
                Container(
                  width: 220,
                  color: theme.colorScheme.surface,
                  child: buildMenu(false),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: getCurrentPage(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// --------------------------------------------------
// DASHBOARD OVERVIEW - MYSQL / PHP API DATA
// --------------------------------------------------

class DashboardOverview extends StatefulWidget {
  const DashboardOverview({super.key});

  @override
  State<DashboardOverview> createState() =>
      _DashboardOverviewState();
}

class _DashboardOverviewState extends State<DashboardOverview> {
  static const Color _blue = Colors.blue;
  static const Color _orange = Colors.orange;
  static const Color _green = Colors.green;
  static const Color _purple = Colors.purple;

  bool isLoading = true;
  String? loadError;

  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> leads = [];
  List<Map<String, dynamic>> tasks = [];

  User? get currentUser => FirebaseAuth.instance.currentUser;

  // --------------------------------------------------
  // API URLS
  // --------------------------------------------------

  String get apiBaseUrl {
    if (kIsWeb) {
      return 'http://localhost/business_crm_api/api';
    }

    if (defaultTargetPlatform == TargetPlatform.android) {
      return 'http://192.168.31.8/business_crm_api/api';
    }

    return 'http://localhost/business_crm_api/api';
  }

  String get customersApiUrl =>
      '$apiBaseUrl/customers/index.php';

  String get leadsApiUrl =>
      '$apiBaseUrl/leads/index.php';

  String get tasksApiUrl =>
      '$apiBaseUrl/tasks/index.php';

  @override
  void initState() {
    super.initState();
    loadDashboardData();
  }

  // --------------------------------------------------
  // AUTHENTICATION HEADERS
  // --------------------------------------------------

  Future<Map<String, String>> _getHeaders() async {
    final user = currentUser;

    if (user == null) {
      throw Exception(
        'Please log in to view dashboard data.',
      );
    }

    final token = await user.getIdToken(true);

    if (token == null || token.isEmpty) {
      throw Exception(
        'Unable to get Firebase authentication token.',
      );
    }

    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  // --------------------------------------------------
  // FETCH RECORDS FROM PHP API
  // --------------------------------------------------

  Future<List<Map<String, dynamic>>> _fetchRecords(
    String url,
  ) async {
    final response = await http
        .get(
          Uri.parse(url),
          headers: await _getHeaders(),
        )
        .timeout(const Duration(seconds: 20));

    dynamic decoded;

    try {
      decoded = jsonDecode(response.body);
    } catch (_) {
      throw Exception(
        'The server returned an invalid response '
        '(HTTP ${response.statusCode}).',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw Exception(
        'Unexpected response from the CRM API.',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['success'] != true) {
      throw Exception(
        (decoded['message'] ??
                'Unable to load dashboard records.')
            .toString(),
      );
    }

    final data = decoded['data'];

    if (data is! List) {
      throw Exception(
        'The CRM API did not return a records list.',
      );
    }

    return data
        .whereType<Map>()
        .map(
          (item) => Map<String, dynamic>.from(item),
        )
        .toList();
  }

  // --------------------------------------------------
  // LOAD DASHBOARD DATA
  // --------------------------------------------------

  Future<void> loadDashboardData() async {
    if (mounted) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      final results = await Future.wait([
        _fetchRecords(customersApiUrl),
        _fetchRecords(leadsApiUrl),
        _fetchRecords(tasksApiUrl),
      ]);

      if (!mounted) return;

      setState(() {
        customers = results[0];
        leads = results[1];
        tasks = results[2];
        isLoading = false;
        loadError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = error
            .toString()
            .replaceFirst('Exception: ', '');
      });
    }
  }

  // --------------------------------------------------
  // STATISTICS CARD
  // --------------------------------------------------

  Widget statCard(
    BuildContext context,
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Icon(
              icon,
              color: color,
              size: 30,
            ),
            Text(
              value,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              title,
              style: TextStyle(
                color: Theme.of(context)
                    .colorScheme
                    .onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // RECENT ACTIVITY ITEM
  // --------------------------------------------------

  Widget activity(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
  ) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor:
            Theme.of(context).colorScheme.primaryContainer,
        child: Icon(
          icon,
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
      title: Text(title),
      subtitle: Text(subtitle),
      trailing: const Icon(
        Icons.arrow_forward_ios,
        size: 15,
      ),
    );
  }

  // --------------------------------------------------
  // DATE HANDLING
  // --------------------------------------------------

  DateTime _recordDate(Map<String, dynamic> data) {
    final rawDate = data['created_at'] ??
        data['createdAt'] ??
        data['updated_at'] ??
        data['updatedAt'];

    if (rawDate is Timestamp) {
      return rawDate.toDate();
    }

    if (rawDate is DateTime) {
      return rawDate;
    }

    if (rawDate != null) {
      return DateTime.tryParse(rawDate.toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0);
    }

    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  // --------------------------------------------------
  // RECENT ACTIVITIES FROM MYSQL RECORDS
  // --------------------------------------------------

  List<Map<String, dynamic>> get recentActivities {
    final items = <Map<String, dynamic>>[];

    for (final customer in customers) {
      final name = customer['customer_name'] ??
          customer['name'] ??
          'Customer';

      items.add({
        'title': 'New customer added',
        'subtitle': name.toString(),
        'icon': Icons.person_add,
        'date': _recordDate(customer),
      });
    }

    for (final lead in leads) {
      final name = lead['lead_name'] ??
          lead['name'] ??
          'Lead';

      items.add({
        'title': 'New lead added',
        'subtitle': name.toString(),
        'icon': Icons.trending_up,
        'date': _recordDate(lead),
      });
    }

    for (final task in tasks) {
      final status = task['status'] ?? 'Updated';
      final title = task['title'] ??
          task['task_title'] ??
          'Task';

      items.add({
        'title': 'Task: $status',
        'subtitle': title.toString(),
        'icon': Icons.task_alt,
        'date': _recordDate(task),
      });
    }

    items.sort((a, b) {
      return (b['date'] as DateTime)
          .compareTo(a['date'] as DateTime);
    });

    return items.take(5).toList();
  }

  // --------------------------------------------------
  // TASK COUNTS
  // --------------------------------------------------

  int get pendingTasks {
    return tasks.where((task) {
      final status =
          (task['status'] ?? '').toString().toLowerCase();

      return status == 'pending';
    }).length;
  }

  int get completedTasks {
    return tasks.where((task) {
      final status =
          (task['status'] ?? '').toString().toLowerCase();

      return status == 'completed';
    }).length;
  }

  // --------------------------------------------------
  // ERROR VIEW
  // --------------------------------------------------

  Widget _errorView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_outlined,
              size: 44,
              color: Colors.orange,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load dashboard data',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              loadError ?? 'An unexpected error occurred.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: loadDashboardData,
              icon: const Icon(Icons.refresh),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }

  // --------------------------------------------------
  // DASHBOARD UI
  // --------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (loadError != null &&
        customers.isEmpty &&
        leads.isEmpty &&
        tasks.isEmpty) {
      return _errorView();
    }

    return RefreshIndicator(
      onRefresh: loadDashboardData,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Dashboard Overview',
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Welcome back! Here is your business summary.',
              style: TextStyle(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (loadError != null) ...[
              const SizedBox(height: 12),
              Text(
                'Some dashboard data could not be refreshed: '
                '$loadError',
                style: const TextStyle(
                  color: Colors.orange,
                ),
              ),
            ],
            const SizedBox(height: 25),

            // LIVE STATISTICS GRID

            LayoutBuilder(
              builder: (context, box) {
                final columns = box.maxWidth > 900
                    ? 4
                    : box.maxWidth > 500
                        ? 2
                        : 1;

                return GridView.count(
                  crossAxisCount: columns,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  shrinkWrap: true,
                  physics:
                      const NeverScrollableScrollPhysics(),
                  childAspectRatio: 1.8,
                  children: [
                    statCard(
                      context,
                      'Total Customers',
                      customers.length.toString(),
                      Icons.people,
                      _blue,
                    ),
                    statCard(
                      context,
                      'Total Leads',
                      leads.length.toString(),
                      Icons.person_search,
                      _orange,
                    ),
                    statCard(
                      context,
                      'Total Sales',
                      'Not tracked',
                      Icons.currency_rupee,
                      _green,
                    ),
                    statCard(
                      context,
                      'Pending Tasks',
                      pendingTasks.toString(),
                      Icons.task_alt,
                      _purple,
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 25),

            // COMPLETED TASKS SUMMARY

            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.green,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment:
                            CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Completed Tasks',
                            style: TextStyle(
                              color: theme.colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            completedTasks.toString(),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${tasks.length} Total Tasks',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 30),

            // RECENT ACTIVITIES

            const Text(
              'Recent Activities',
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),

            Card(
              child: recentActivities.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(25),
                      child: Center(
                        child: Text(
                          'No recent activities found.',
                        ),
                      ),
                    )
                  : Column(
                      children: [
                        for (int i = 0;
                            i < recentActivities.length;
                            i++) ...[
                          activity(
                            context,
                            recentActivities[i]['title']
                                as String,
                            recentActivities[i]['subtitle']
                                as String,
                            recentActivities[i]['icon']
                                as IconData,
                          ),
                          if (i != recentActivities.length - 1)
                            const Divider(height: 1),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
