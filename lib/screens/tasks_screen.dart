import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key});

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  final searchController = TextEditingController();

  User? get user => FirebaseAuth.instance.currentUser;

  String searchText = '';
  String selectedStatus = 'All';

  bool isLoading = true;
  String? loadError;

  List<Map<String, dynamic>> tasks = [];
  List<Map<String, dynamic>> customers = [];
  List<Map<String, dynamic>> leads = [];
  List<Map<String, dynamic>> organizations = [];

  String? relationshipLoadError;

  static const green = Color(0xFF00C853);
  static const muted = Color(0xFF9AA69D);
  static const card = Color(0xFF121A15);

  bool get isDark => Theme.of(context).brightness == Brightness.dark;

  Color get surfaceColor =>
      isDark ? card : Theme.of(context).colorScheme.surface;

  Color get primaryText =>
      Theme.of(context).colorScheme.onSurface;

  Color get secondaryText => isDark
      ? muted
      : Theme.of(context).colorScheme.onSurfaceVariant;

  Color get borderColor => isDark
      ? Colors.white.withValues(alpha: 0.07)
      : Theme.of(context).colorScheme.outline.withValues(alpha: 0.25);

  Color get inputColor =>
      isDark ? const Color(0xFF1A241D) : surfaceColor;

  Color get accentText =>
      isDark ? const Color(0xFF69F0AE) : const Color(0xFF087A3B);

  final statuses = ['All', 'Pending', 'In Progress', 'Completed'];

  String get baseUrl {
    if (kIsWeb || defaultTargetPlatform == TargetPlatform.windows) {
      return 'http://localhost/business_crm_api/api';
    }

    return 'http://192.168.31.8/business_crm_api/api';
  }

  String get apiUrl => '$baseUrl/tasks/index.php';
  String get customersUrl => '$baseUrl/customers/index.php';
  String get leadsUrl => '$baseUrl/leads/index.php';
  String get organizationsUrl => '$baseUrl/organizations/index.php';

  @override
  void initState() {
    super.initState();
    loadTasks();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  // =====================================================
  // API HELPERS
  // =====================================================

  Future<Map<String, String>> getHeaders() async {
    final current = user;

    if (current == null) {
      throw Exception('Please log in to continue.');
    }

    final token = await current.getIdToken();

    if (token == null || token.isEmpty) {
      throw Exception('Unable to get Firebase authentication token.');
    }

    return {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Map<String, dynamic> decodeResponse(http.Response response) {
    final decoded = jsonDecode(response.body);

    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid response from server.');
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['success'] != true) {
      throw Exception(
        decoded['message'] ?? 'Request failed (${response.statusCode}).',
      );
    }

    return decoded;
  }

  // Fetch customers, leads and organizations.
  Future<List<Map<String, dynamic>>> fetchRecords(String url) async {
    final response = await http
        .get(Uri.parse(url), headers: await getHeaders())
        .timeout(const Duration(seconds: 20));

    final result = decodeResponse(response);
    final data = result['data'];

    if (data is! List) {
      throw Exception('The server returned an invalid records list.');
    }

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> loadRelatedRecords() async {
    try {
      final results = await Future.wait([
        fetchRecords(customersUrl),
        fetchRecords(leadsUrl),
        fetchRecords(organizationsUrl),
      ]);

      if (!mounted) return;

      setState(() {
        customers = results[0];
        leads = results[1];
        organizations = results[2];
        relationshipLoadError = null;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        relationshipLoadError =
            error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // Fetch tasks from PHP API.
  Future<void> loadTasks() async {
    if (user == null) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = 'Please log in to view tasks.';
      });

      return;
    }

    if (mounted) {
      setState(() {
        isLoading = true;
        loadError = null;
      });
    }

    try {
      final response = await http
          .get(Uri.parse(apiUrl), headers: await getHeaders())
          .timeout(const Duration(seconds: 20));

      final result = decodeResponse(response);
      final data = result['data'];

      if (data is! List) {
        throw Exception('The server returned an invalid tasks list.');
      }

      final loadedTasks = data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();

      if (!mounted) return;

      setState(() {
        tasks = loadedTasks;
        isLoading = false;
        loadError = null;
      });

      await loadRelatedRecords();
    } catch (error) {
      if (!mounted) return;

      setState(() {
        isLoading = false;
        loadError = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  // =====================================================
  // ADD / UPDATE TASK
  // =====================================================

  Future<String?> saveTask(
    Map<String, dynamic> task, {
    String? id,
  }) async {
    try {
      final body = {
        'task_title': task['title'],
        'description': task['description'],
        'priority': task['priority'],
        'status': task['status'],
        'due_date': (task['dueDate'] as DateTime).toIso8601String(),
        'customer_id': task['customerId'],
        'lead_id': task['leadId'],
        'organization_id': task['organizationId'],
      };

      final headers = await getHeaders();

      final http.Response response;

      if (id == null) {
        response = await http
            .post(
              Uri.parse(apiUrl),
              headers: headers,
              body: jsonEncode(body),
            )
            .timeout(const Duration(seconds: 20));
      } else {
        response = await http
            .put(
              Uri.parse(apiUrl),
              headers: headers,
              body: jsonEncode({
                ...body,
                'id': int.parse(id),
              }),
            )
            .timeout(const Duration(seconds: 20));
      }

      decodeResponse(response);

      await loadTasks();

      return null;
    } catch (error) {
      return error.toString().replaceFirst('Exception: ', '');
    }
  }

  // =====================================================
  // DELETE TASK
  // =====================================================

  Future<void> deleteTask(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: surfaceColor,
        title: Text(
          'Delete Task?',
          style: TextStyle(color: primaryText),
        ),
        content: Text(
          'Are you sure you want to delete this task?',
          style: TextStyle(color: secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final uri = Uri.parse(apiUrl).replace(
        queryParameters: {'id': id},
      );

      final response = await http
          .delete(uri, headers: await getHeaders())
          .timeout(const Duration(seconds: 20));

      decodeResponse(response);

      await loadTasks();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Task deleted successfully.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Delete failed: ${error.toString().replaceFirst('Exception: ', '')}',
          ),
        ),
      );
    }
  }

  // =====================================================
  // ADD / EDIT TASK DIALOG
  // =====================================================

  Future<void> showTaskDialog({
    String? id,
    Map<String, dynamic>? data,
  }) async {
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please log in to manage tasks.'),
        ),
      );
      return;
    }

    if (customers.isEmpty && leads.isEmpty && organizations.isEmpty) {
      await loadRelatedRecords();
    }

    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (_) => _TaskDialog(
        id: id,
        data: data ?? {},
        customers: customers,
        leads: leads,
        organizations: organizations,
        relationshipLoadError: relationshipLoadError,
        onSave: (task) => saveTask(task, id: id),
      ),
    );
  }

  // =====================================================
  // COLORS AND UI HELPERS
  // =====================================================

  Color priorityColor(String priority) {
    switch (priority) {
      case 'High':
        return Colors.redAccent;
      case 'Medium':
        return Colors.orange;
      default:
        return accentText;
    }
  }

  Color statusColor(String status) {
    switch (status) {
      case 'Completed':
        return green;
      case 'In Progress':
        return Colors.lightBlue;
      default:
        return Colors.orange;
    }
  }

  Widget _summary(String title, int value, IconData icon) {
    return Container(
      width: 150,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: green),
          const SizedBox(height: 9),
          Text(
            '$value',
            style: TextStyle(
              color: primaryText,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              color: secondaryText,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tag(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 5,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  // Find a linked record name using its database ID.
  String? relatedName(
    dynamic id,
    List<Map<String, dynamic>> records,
    String nameKey,
  ) {
    if (id == null) return null;

    for (final record in records) {
      if (record['id'].toString() == id.toString()) {
        return record[nameKey]?.toString();
      }
    }

    return null;
  }

  Widget _relationshipLine(IconData icon, String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(
            icon,
            color: accentText,
            size: 13,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: secondaryText,
                fontSize: 11,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // =====================================================
  // INDIVIDUAL TASK CARD
  // =====================================================

  Widget _taskCard(Map<String, dynamic> data) {
    final id = data['id'].toString();
    final title = (data['task_title'] ?? 'Untitled Task').toString();
    final description = (data['description'] ?? '').toString();
    final priority = (data['priority'] ?? 'Medium').toString();
    final status = (data['status'] ?? 'Pending').toString();

    final customerName =
        relatedName(data['customer_id'], customers, 'customer_name');

    // Leads API returns lead_name using the JSON key "name".
    final leadName =
        relatedName(data['lead_id'], leads, 'name');

    final organizationName = relatedName(
      data['organization_id'],
      organizations,
      'organization_name',
    );

    DateTime? dueDate;
    final rawDate = data['due_date'];

    if (rawDate != null && rawDate.toString().isNotEmpty) {
      dueDate = DateTime.tryParse(rawDate.toString());
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: green.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              Icons.task_alt,
              color: accentText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: primaryText,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    description,
                    style: TextStyle(
                      color: secondaryText,
                      fontSize: 12,
                    ),
                  ),
                ],
                const SizedBox(height: 9),
                Wrap(
                  spacing: 7,
                  runSpacing: 7,
                  children: [
                    _tag(priority, priorityColor(priority)),
                    _tag(status, statusColor(status)),
                  ],
                ),
                if (customerName != null ||
                    leadName != null ||
                    organizationName != null) ...[
                  const SizedBox(height: 9),
                  if (customerName != null)
                    _relationshipLine(
                      Icons.person_outline,
                      customerName,
                    ),
                  if (leadName != null)
                    _relationshipLine(
                      Icons.track_changes,
                      leadName,
                    ),
                  if (organizationName != null)
                    _relationshipLine(
                      Icons.business_outlined,
                      organizationName,
                    ),
                ],
                if (dueDate != null) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        color: secondaryText,
                        size: 13,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Due ${dueDate.day}/${dueDate.month}/${dueDate.year}',
                        style: TextStyle(
                          color: secondaryText,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          PopupMenuButton<String>(
            color: surfaceColor,
            icon: Icon(
              Icons.more_vert,
              color: secondaryText,
            ),
            onSelected: (value) {
              if (value == 'edit') {
                showTaskDialog(id: id, data: data);
              } else if (value == 'delete') {
                deleteTask(id);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'edit',
                child: Text(
                  'Edit',
                  style: TextStyle(color: primaryText),
                ),
              ),
              const PopupMenuItem(
                value: 'delete',
                child: Text(
                  'Delete',
                  style: TextStyle(color: Colors.redAccent),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // =====================================================
  // MAIN BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    if (user == null) {
      return Center(
        child: Text(
          'Please log in to view tasks.',
          style: TextStyle(color: primaryText),
        ),
      );
    }

    if (isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: green),
      );
    }

    if (loadError != null && tasks.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                color: Colors.redAccent,
                size: 35,
              ),
              const SizedBox(height: 12),
              Text(
                loadError!,
                textAlign: TextAlign.center,
                style: TextStyle(color: secondaryText),
              ),
              const SizedBox(height: 15),
              FilledButton.icon(
                onPressed: loadTasks,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                ),
              ),
            ],
          ),
        ),
      );
    }

    int countStatus(String value) =>
        tasks.where((task) => task['status'] == value).length;

    final query = searchText.toLowerCase().trim();

    final filtered = tasks.where((task) {
      final title =
          (task['task_title'] ?? '').toString().toLowerCase();

      final description =
          (task['description'] ?? '').toString().toLowerCase();

      return (title.contains(query) || description.contains(query)) &&
          (selectedStatus == 'All' ||
              task['status'] == selectedStatus);
    }).toList();

    return RefreshIndicator(
      color: green,
      onRefresh: loadTasks,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 25),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tasks',
              style: TextStyle(
                color: primaryText,
                fontSize: 25,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Create, organize and track your business tasks.',
              style: TextStyle(
                color: secondaryText,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 18),

            // Summary cards.
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _summary(
                  'Total Tasks',
                  tasks.length,
                  Icons.assignment_outlined,
                ),
                _summary(
                  'Pending',
                  countStatus('Pending'),
                  Icons.pending_actions,
                ),
                _summary(
                  'In Progress',
                  countStatus('In Progress'),
                  Icons.timelapse,
                ),
                _summary(
                  'Completed',
                  countStatus('Completed'),
                  Icons.task_alt,
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Search.
            TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() => searchText = value);
              },
              style: TextStyle(color: primaryText),
              decoration: InputDecoration(
                hintText: 'Search tasks...',
                hintStyle: TextStyle(
                  color: secondaryText,
                  fontSize: 12,
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  color: green,
                ),
                filled: true,
                fillColor: inputColor,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: borderColor),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: green),
                ),
              ),
            ),

            const SizedBox(height: 11),

            // Add task button.
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => showTaskDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Add New Task'),
                style: FilledButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Status filters.
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: statuses.map((status) {
                  final selected = selectedStatus == status;

                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(status),
                      selected: selected,
                      selectedColor: green,
                      backgroundColor: surfaceColor,
                      side: BorderSide(color: borderColor),
                      labelStyle: TextStyle(
                        color: selected ? Colors.black : primaryText,
                        fontWeight: FontWeight.w600,
                      ),
                      onSelected: (_) {
                        setState(() => selectedStatus = status);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 18),

            Row(
              children: [
                Expanded(
                  child: Text(
                    'All Tasks',
                    style: TextStyle(
                      color: primaryText,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${filtered.length} records',
                  style: TextStyle(
                    color: secondaryText,
                    fontSize: 12,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            if (filtered.isEmpty)
              Padding(
                padding: const EdgeInsets.all(35),
                child: Center(
                  child: Text(
                    'No tasks found. Add a task or change your filters.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: secondaryText),
                  ),
                ),
              )
            else
              ...filtered.map(_taskCard),
          ],
        ),
      ),
    );
  }
}

// =====================================================
// ADD / EDIT TASK DIALOG
// =====================================================

class _TaskDialog extends StatefulWidget {
  final String? id;
  final Map<String, dynamic> data;

  final List<Map<String, dynamic>> customers;
  final List<Map<String, dynamic>> leads;
  final List<Map<String, dynamic>> organizations;

  final String? relationshipLoadError;

  final Future<String?> Function(Map<String, dynamic>) onSave;

  const _TaskDialog({
    required this.id,
    required this.data,
    required this.customers,
    required this.leads,
    required this.organizations,
    required this.relationshipLoadError,
    required this.onSave,
  });

  @override
  State<_TaskDialog> createState() => _TaskDialogState();
}

class _TaskDialogState extends State<_TaskDialog> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController titleController;
  late final TextEditingController descriptionController;

  late String priority;
  late String status;
  late DateTime dueDate;

  int? customerId;
  int? leadId;
  int? organizationId;

  bool saving = false;

  final priorities = ['Low', 'Medium', 'High'];
  final statuses = ['Pending', 'In Progress', 'Completed'];

  static const green = Color(0xFF00C853);
  static const muted = Color(0xFF9AA69D);
  static const card = Color(0xFF121A15);

  bool get isDark => Theme.of(context).brightness == Brightness.dark;

  Color get surfaceColor =>
      isDark ? card : Theme.of(context).colorScheme.surface;

  Color get primaryText =>
      Theme.of(context).colorScheme.onSurface;

  Color get secondaryText => isDark
      ? muted
      : Theme.of(context).colorScheme.onSurfaceVariant;

  Color get inputColor =>
      isDark ? const Color(0xFF1A241D) : surfaceColor;

  Color get borderColor => isDark
      ? Colors.white.withValues(alpha: 0.08)
      : Theme.of(context).colorScheme.outline.withValues(alpha: 0.25);

  Color get accentText =>
      isDark ? const Color(0xFF69F0AE) : const Color(0xFF087A3B);

  int? _parseId(dynamic value) {
    if (value == null) return null;
    return int.tryParse(value.toString());
  }

  int? _validInitialId(
    dynamic value,
    List<Map<String, dynamic>> records,
  ) {
    final parsed = _parseId(value);

    if (parsed == null) return null;

    for (final record in records) {
      if (_parseId(record['id']) == parsed) {
        return parsed;
      }
    }

    return null;
  }

  @override
  void initState() {
    super.initState();

    titleController = TextEditingController(
      text: widget.data['task_title']?.toString() ?? '',
    );

    descriptionController = TextEditingController(
      text: widget.data['description']?.toString() ?? '',
    );

    final savedPriority = widget.data['priority']?.toString();

    priority = priorities.contains(savedPriority)
        ? savedPriority!
        : 'Medium';

    final savedStatus = widget.data['status']?.toString();

    status = statuses.contains(savedStatus)
        ? savedStatus!
        : 'Pending';

    final savedDate = widget.data['due_date']?.toString();

    dueDate = savedDate != null
        ? (DateTime.tryParse(savedDate) ?? DateTime.now())
        : DateTime.now();

    customerId = _validInitialId(
      widget.data['customer_id'],
      widget.customers,
    );

    leadId = _validInitialId(
      widget.data['lead_id'],
      widget.leads,
    );

    organizationId = _validInitialId(
      widget.data['organization_id'],
      widget.organizations,
    );
  }

  @override
  void dispose() {
    titleController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: dueDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: green,
              onPrimary: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );

    if (selected != null && mounted) {
      setState(() => dueDate = selected);
    }
  }

  Future<void> save() async {
    if (!formKey.currentState!.validate()) return;

    setState(() => saving = true);

    final error = await widget.onSave({
      'title': titleController.text.trim(),
      'description': descriptionController.text.trim(),
      'priority': priority,
      'status': status,
      'dueDate': dueDate,
      'customerId': customerId,
      'leadId': leadId,
      'organizationId': organizationId,
    });

    if (!mounted) return;

    if (error == null) {
      Navigator.pop(context);
    } else {
      setState(() => saving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  // =====================================================
  // DROPDOWN
  // =====================================================

  Widget dropdown(
    String label,
    String value,
    List<String> options,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: DropdownButtonFormField<String>(
        key: ValueKey('$label-$value'),
        initialValue: value,
        dropdownColor: surfaceColor,
        style: TextStyle(color: primaryText),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: secondaryText),
          filled: true,
          fillColor: inputColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: green),
          ),
        ),
        items: options.map((option) {
          return DropdownMenuItem(
            value: option,
            child: Text(
              option,
              style: TextStyle(color: primaryText),
            ),
          );
        }).toList(),
        onChanged: saving ? null : onChanged,
      ),
    );
  }

  // Customer / Lead / Organization dropdown.
  Widget relatedDropdown({
    required String label,
    required int? value,
    required List<Map<String, dynamic>> records,
    required String nameKey,
    required ValueChanged<int?> onChanged,
  }) {
    final items = <DropdownMenuItem<int?>>[
      DropdownMenuItem<int?>(
        value: null,
        child: Text(
          'None',
          style: TextStyle(color: primaryText),
        ),
      ),
      ...records.map((record) {
        final recordId = int.tryParse(record['id'].toString());

        return DropdownMenuItem<int?>(
          value: recordId,
          child: Text(
            (record[nameKey] ?? 'Unnamed').toString(),
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: primaryText),
          ),
        );
      }).where((item) => item.value != null),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: DropdownButtonFormField<int?>(
        key: ValueKey('$label-$value'),
        initialValue: value,
        isExpanded: true,
        dropdownColor: surfaceColor,
        style: TextStyle(color: primaryText),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: secondaryText),
          filled: true,
          fillColor: inputColor,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide(color: borderColor),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: green),
          ),
        ),
        items: items,
        onChanged: saving ? null : onChanged,
      ),
    );
  }

  // =====================================================
  // DIALOG BUILD
  // =====================================================

  @override
  Widget build(BuildContext context) {
    final editing = widget.id != null;

    return AlertDialog(
      backgroundColor: surfaceColor,
      title: Text(
        editing ? 'Edit Task' : 'Add New Task',
        style: TextStyle(color: primaryText),
      ),
      content: SizedBox(
        width: 430,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: titleController,
                  maxLength: 150,
                  style: TextStyle(color: primaryText),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Task title is required.';
                    }

                    return null;
                  },
                  decoration: InputDecoration(
                    labelText: 'Task Title *',
                    labelStyle: TextStyle(color: secondaryText),
                    prefixIcon: const Icon(Icons.assignment_outlined),
                    filled: true,
                    fillColor: inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: green),
                    ),
                  ),
                ),

                const SizedBox(height: 13),

                TextFormField(
                  controller: descriptionController,
                  maxLines: 3,
                  style: TextStyle(color: primaryText),
                  decoration: InputDecoration(
                    labelText: 'Description',
                    labelStyle: TextStyle(color: secondaryText),
                    prefixIcon: const Icon(Icons.notes_outlined),
                    filled: true,
                    fillColor: inputColor,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: green),
                    ),
                  ),
                ),

                const SizedBox(height: 13),

                dropdown('Priority', priority, priorities, (value) {
                  if (value != null) {
                    setState(() => priority = value);
                  }
                }),

                dropdown('Status', status, statuses, (value) {
                  if (value != null) {
                    setState(() => status = value);
                  }
                }),

                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Text(
                      'Link this task (optional)',
                      style: TextStyle(
                        color: accentText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),

                relatedDropdown(
                  label: 'Customer',
                  value: customerId,
                  records: widget.customers,
                  nameKey: 'customer_name',
                  onChanged: (value) {
                    setState(() => customerId = value);
                  },
                ),

                relatedDropdown(
                  label: 'Lead',
                  value: leadId,
                  records: widget.leads,
                  // Leads API uses "name" for lead_name.
                  nameKey: 'name',
                  onChanged: (value) {
                    setState(() => leadId = value);
                  },
                ),

                relatedDropdown(
                  label: 'Organization',
                  value: organizationId,
                  records: widget.organizations,
                  nameKey: 'organization_name',
                  onChanged: (value) {
                    setState(() => organizationId = value);
                  },
                ),

                if (widget.relationshipLoadError != null)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Some linked-record lists could not be loaded. '
                      'You can still save this task without linking records.',
                      style: TextStyle(
                        color: Colors.orange,
                        fontSize: 11,
                      ),
                    ),
                  ),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.calendar_month,
                    color: green,
                  ),
                  title: Text(
                    'Due Date',
                    style: TextStyle(color: primaryText),
                  ),
                  subtitle: Text(
                    '${dueDate.day}/${dueDate.month}/${dueDate.year}',
                    style: TextStyle(color: secondaryText),
                  ),
                  trailing: TextButton(
                    onPressed: saving ? null : chooseDate,
                    child: const Text('Change'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: saving ? null : save,
          style: FilledButton.styleFrom(
            backgroundColor: green,
            foregroundColor: Colors.black,
          ),
          child: saving
              ? const SizedBox(
                  width: 17,
                  height: 17,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.black,
                  ),
                )
              : Text(editing ? 'Update Task' : 'Save Task'),
        ),
      ],
    );
  }
}