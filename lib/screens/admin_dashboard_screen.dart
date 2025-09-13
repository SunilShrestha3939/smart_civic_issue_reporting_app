import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart'; // Import fl_chart
import 'package:smart_civic_app/models/issue.dart';
import 'package:smart_civic_app/screens/issue_detail_screen.dart';
import 'package:smart_civic_app/providers/app_provider.dart';
import 'package:smart_civic_app/screens/issue_map_screen.dart'; 
import 'package:smart_civic_app/screens/login_screen.dart';
import 'package:smart_civic_app/screens/register_authority_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  late Future<void> _fetchIssuesFuture;

  // Define available statuses
  // final List<String> _statuses = ['Pending', 'In Progress', 'Resolved', 'Rejected', 'open'];
  final List<String> _statuses = [
    'Pending',
    'Verifying', // New status for admin initial review
    'Accepted',
    // 'In_progress',
    // 'Resolved',
    'Rejected',
    // 'assigned_to_authority' // New status, typically set by backend
  ];

  // --- New State for In-Place Expansion ---
  String? _selectedIssueIdForExpansion; // Stores the ID of the issue currently expanded, if its null then no issue is expanded.
  String? _selectedPriority; // Stores the selected priority for the expanded "Accepted" issue 
  final TextEditingController _adminCommentsController = TextEditingController(); // its initiallized in initState and disposed in dispose method.

  // --- Helper mapping for 'Concerned Authority' display ---
  // This is a frontend-only mapping for display purposes.
  // The actual backend assignment is handled by the `accepted` status logic.
  final Map<String, String> _categoryToAuthorityName = {
    'Pothole': 'Road Department',
    'Water Leakage': 'Water Department',
    'Garbage Collection': 'Sanitation Department',
    'Street Light Repair': 'Municipal Lighting',
    // 'Electricity Outage': 'Electricity Authority',
    // 'Public Property Damage': 'Public Works Department',
    // 'Traffic Management': 'Traffic Police',
    // 'Drainage Blockage': 'Sewerage Department',
    // 'Tree Management': 'Forestry & Parks',
    // 'Noise Pollution': 'Environmental Protection Agency',
    // // Add more mappings as per your categories
  };

  @override
  void initState() {
    super.initState();
    _fetchIssuesFuture = Future.microtask(() =>
        Provider.of<AppProvider>(context, listen: false).fetchIssues()); // fetchIssues() is called without userSpecific: true, meaning it fetches all issues.
  }

  void _refreshIssues() {
    setState(() {
      _fetchIssuesFuture = Provider.of<AppProvider>(context, listen: false).fetchIssues();
      // Clear expansion state on refresh
      _selectedIssueIdForExpansion = null;
      _selectedPriority = null;
      _adminCommentsController.clear();
    });
  }

  void _logout() async {
    final appProvider = Provider.of<AppProvider>(context, listen: false);
    await appProvider.clearAuthToken(); // Clear token
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logged out successfully!')),
    );
    // Navigator.of(context).pushAndRemoveUntil(..., (route) => false). This pushes the new route (LoginScreen) and removes all previous routes from the stack. This prevents the user from pressing the back button and accidentally returning to a logged-in HomeScreen.
    Navigator.of(context).pushAndRemoveUntil( // Navigate to login and clear all previous routes
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (Route<dynamic> route) => false,
    );
  }

  // --- Modified Handle status update to use new Admin method ---
  Future<void> _handleAdminStatusUpdate(
      Issue issue, String newStatus,
      {String? priority, String? adminComments}) async {
    final appProvider = Provider.of<AppProvider>(context, listen: false);
    bool success;
    print('inside _handleAdminStatusUpdate');
    if (newStatus == 'Accepted') {
      // Use the new updateIssueByAdmin method for 'Accepted' status
      success = await appProvider.updateIssueByAdmin(
        issueId: issue.id,
        newStatus: newStatus,
        priority: priority,
        adminComments: adminComments,
      );
    } else {
      // For other statuses ('Verifying', 'Rejected'), use the general update method
      // if it's still intended for simple admin changes.
      // Alternatively, you could route all admin changes through updateIssueByAdmin
      // even if priority/comments are null. For now, following user's implied intent.
      success = await appProvider.updateIssueGeneralStatus(issue.id, newStatus);
    }

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status for ${issue.title} updated to $newStatus')),
      );
      // Collapse the expanded card after successful update
      setState(() {
        _selectedIssueIdForExpansion = null;
        _selectedPriority = null;
        _adminCommentsController.clear();
      });
      // The AppProvider's update methods call notifyListeners(), so the UI will rebuild.
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(appProvider.issuesErrorMessage ?? 'Failed to update status.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  

  // Handle status update
  // Future<void> _updateStatus(Issue issue, String newStatus) async {
  //   final appProvider = Provider.of<AppProvider>(context, listen: false);
  //   bool success = await appProvider.updateIssueStatus(issue.id, newStatus);

  //   if (success) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text('Status for ${issue.title} updated to $newStatus')),
  //     );
  //     // We don't need to call _refreshIssues() on success because AppProvider.updateIssueStatus already updates the local _issues list and calls notifyListeners(), which automatically rebuilds this Consumer widget.
  //   } else {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(appProvider.issuesErrorMessage ?? 'Failed to update status.'),
  //         backgroundColor: Colors.red,
  //       ),
  //     );
  //   }
  // }

  // Charting Helper Methods  [_getIssueStatusDistribution] and [_getIssueCategoryDistribution]
  // takes the list of issues then use map to count occurrences of each status and category
  // then transform the counts into List<PieChartSectionData> which is format expected by fl_chart's PieChart widget.
  // colors are assigned based on the status or category, cycling through a predefined list of colors.
  // title property are set to show the status or category name along with the count in parentheses.

  List<PieChartSectionData> _getIssueStatusDistribution(List<Issue> issues) {
    Map<String, int> statusCounts = {};
    for (var status in _statuses) {
      statusCounts[status] = 0; // Initialize all known status counts to 0
    }
    // Count actual statuses
    for (var issue in issues) {
      statusCounts.update(issue.status, (value) => value + 1, ifAbsent: () => 1);
    }

    final colors = [
      Colors.orange, // Pending
      Colors.blue,    // In Progress
      Colors.green,   // Resolved
      Colors.red,     // Rejected
      Colors.grey,    // Fallback for any unknown status
    ];

    List<PieChartSectionData> sections = [];
    int colorIndex = 0;
    // Sort keys to maintain consistent color mapping if possible
    final sortedStatusKeys = statusCounts.keys.toList()..sort((a, b) {
      // Custom sort order based on _statuses list
      final indexA = _statuses.indexOf(a);
      final indexB = _statuses.indexOf(b);
      if (indexA != -1 && indexB != -1) return indexA.compareTo(indexB);
      if (indexA != -1) return -1; // Keep known statuses first
      if (indexB != -1) return 1;
      return a.compareTo(b); // Alphabetical for unknown statuses
    });


    for (var status in sortedStatusKeys) {
      final count = statusCounts[status]!;
      if (count > 0) {
        sections.add(
          PieChartSectionData(
            color: colors[colorIndex % colors.length], // Cycle through colors
            value: count.toDouble(),
            title: '$status\n(${count})',
            radius: 50,
            titleStyle: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
            showTitle: true,
          ),
        );
      }
      colorIndex++;
    }
    return sections;
  }

  List<PieChartSectionData> _getIssueCategoryDistribution(List<Issue> issues) {
    Map<String, int> categoryCounts = {};
    for (var issue in issues) {
      categoryCounts.update(issue.category, (value) => value + 1, ifAbsent: () => 1);
    }

    final categoryColors = [
      Colors.purple,
      Colors.teal,
      Colors.brown,
      Colors.indigo,
      Colors.amber,
      Colors.cyan,
      Colors.deepOrange,
      Colors.lime,
      Colors.pink,
      Colors.lightGreen,
    ];

    List<PieChartSectionData> sections = [];
    int colorIndex = 0;
    // Sort categories alphabetically for consistent display
    final sortedCategoryKeys = categoryCounts.keys.toList()..sort();

    for (var category in sortedCategoryKeys) {
      final count = categoryCounts[category]!;
      if (count > 0) {
        sections.add(
          PieChartSectionData(
            color: categoryColors[colorIndex % categoryColors.length], // Cycle through colors
            value: count.toDouble(),
            title: '$category\n(${count})',
            radius: 50,
            titleStyle: const TextStyle(
                fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white),
            showTitle: true,
          ),
        );
      }
      colorIndex++;
    }
    return sections;
  }

  @override
  void dispose() {
    _adminCommentsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, appProvider, child) {
        // final Brightness brightness = Theme.of(context).brightness;

        if (!appProvider.isAdmin) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Access Denied'),
              backgroundColor: Theme.of(context).colorScheme.error, // Use theme's error color
              actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
              IconButton(
                icon: Icon(appProvider.themeMode == ThemeMode.light ? Icons.dark_mode : Icons.light_mode),
                onPressed: () {
                  appProvider.toggleTheme();
                },
              ),
            ],
            ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock, color: Theme.of(context).colorScheme.error, size: 60),
                    SizedBox(height: 20),
                    Text(
                      'Access Denied: You must be an administrator to view this dashboard.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18, color: Theme.of(context).colorScheme.error),
                    ),
                    SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _logout,
                      child: const Text('Logout'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (appProvider.isIssuesLoading) {
          return Scaffold( 
            appBar: AppBar(
            title: const Text('Admin Dashboard'),
            // backgroundColor: Theme.of(context).appBarTheme.backgroundColor, // Use app bar theme color
            backgroundColor: Colors.blue,
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
              IconButton(
                icon: Icon(appProvider.themeMode == ThemeMode.light ? Icons.dark_mode : Icons.light_mode),
                onPressed: () {
                  appProvider.toggleTheme();
                },
              ),
            ],
          ),
            body: const Center(child: CircularProgressIndicator()),
          );
        }

        if (appProvider.issuesErrorMessage != null) {
          return Scaffold( 
            appBar: AppBar(
            title: const Text('Admin Dashboard'),
            // backgroundColor: Theme.of(context).appBarTheme.backgroundColor, // Use app bar theme color
            backgroundColor: Colors.blue,
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
              IconButton(
                icon: Icon(appProvider.themeMode == ThemeMode.light ? Icons.dark_mode : Icons.light_mode),
                onPressed: () {
                  appProvider.toggleTheme();
                },
              ),
            ],
          ),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 50),
                    SizedBox(height: 10),
                    Text(
                      appProvider.issuesErrorMessage!,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 16),
                    ),
                    SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _refreshIssues,
                      child: const Text('Retry Fetch Issues'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (appProvider.issues.isEmpty) {
          return Scaffold( 
            appBar: AppBar(
            title: const Text('Admin Dashboard'),
            // backgroundColor: Theme.of(context).appBarTheme.backgroundColor, // Use app bar theme color
            backgroundColor: Colors.blue,
            actions: [
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
              IconButton(
                icon: Icon(appProvider.themeMode == ThemeMode.light ? Icons.dark_mode : Icons.light_mode),
                onPressed: () {
                  appProvider.toggleTheme();
                },
              ),
            ],
          ),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.info_outline, color: Theme.of(context).colorScheme.onSurfaceVariant, size: 50),
                  const SizedBox(height: 10),
                  Text(
                    'No issues found in the system.',
                    style: TextStyle(fontSize: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: _refreshIssues,
                    child: const Text('Refresh Issues'),
                  ),
                ],
              ),
            ),
          );
        }

        final statusSections = _getIssueStatusDistribution(appProvider.issues);
        final categorySections = _getIssueCategoryDistribution(appProvider.issues);

        return Scaffold( // Add Scaffold to the main return for consistent theming
          appBar: AppBar(
            title: const Text('Admin Dashboard'),
            // backgroundColor: Theme.of(context).appBarTheme.backgroundColor, // Use app bar theme color
            backgroundColor: Colors.blue,
            actions: [
              IconButton(
                icon: Icon(Icons.person_add),
                tooltip: 'Register Authority',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (context) => RegisterAuthorityScreen()),
                  );
                },
              ),
              IconButton(
                icon: const Icon(Icons.logout),
                onPressed: _logout,
              ),
              IconButton(
                icon: Icon(appProvider.themeMode == ThemeMode.light ? Icons.dark_mode : Icons.light_mode),
                onPressed: () {
                  appProvider.toggleTheme();
                },
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
                _refreshIssues(); // Triggers the setState and data fetch
              },
            // SingleChildScrollView. This is crucial because we're adding charts (which have fixed heights) and a ListView.builder inside a Column. Without it, you'd get layout errors.  
            child: SingleChildScrollView( // Use SingleChildScrollView to accommodate charts and list
              physics: const AlwaysScrollableScrollPhysics(), // // Allow refresh even if content fits
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Issue Status Distribution Chart
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Issue Status Distribution (${appProvider.issues.length} total)',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 200, // Fixed height for the chart
                          child: PieChart(
                            PieChartData( // it configures the chart using [sections]
                              sections: statusSections,
                              centerSpaceRadius: 40,
                              sectionsSpace: 2,
                              pieTouchData: PieTouchData(
                                touchCallback: (FlTouchEvent event, PieTouchResponse? pieTouchResponse) {
                                  if (pieTouchResponse != null && pieTouchResponse.touchedSection != null) {
                                    final touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
                                    final section = statusSections[touchedIndex];
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('${section.title}')),
                                    );
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
          
                  // Issue Category Distribution Chart
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Issue Category Distribution',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 200, // Fixed height for the chart
                          child: PieChart(
                            PieChartData(
                              sections: categorySections,
                              centerSpaceRadius: 40,
                              sectionsSpace: 2,
                              pieTouchData: PieTouchData(
                                touchCallback: (FlTouchEvent event, PieTouchResponse? pieTouchResponse) {
                                  if (pieTouchResponse != null && pieTouchResponse.touchedSection != null) {
                                    final touchedIndex = pieTouchResponse.touchedSection!.touchedSectionIndex;
                                    final section = categorySections[touchedIndex];
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text('${section.title}')),
                                    );
                                  }
                                },
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(),
          
                  // View Issues on Map Button (for admin)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (context) => IssueMapScreen(issues: appProvider.issues),
                        ));
                      },
                      icon: const Icon(Icons.map),
                      label: const Text('View All Issues on Map'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(40), // Make button wider
                      ),
                    ),
                  ),
                  const Divider(),
          
                  // Existing Issue List
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: Text(
                      'All Issues (Tap to expand/update)',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  ListView.builder(
                    //shrinkWrap: true is important when ListView.builder is inside a Column (or SingleChildScrollView) to make it take only the space it needs.
                    shrinkWrap: true, // Important for nested scrollables
                    // physics: const NeverScrollableScrollPhysics() is used to prevent the ListView from having its own independent scroll, allowing the SingleChildScrollView to handle all scrolling.
                    physics: const NeverScrollableScrollPhysics(), // Disable inner scroll
                    itemCount: appProvider.issues.length,
                    itemBuilder: (context, index) {
                      final issue = appProvider.issues[index];
                      final bool isExpanded = _selectedIssueIdForExpansion == issue.id;
          
                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        elevation: 3,
                        child: Column(  // Use a Column to stack the basic card and the expansion
                          children: [
                            // If appProvider.isAdmin is true, tapping toggles the _selectedIssueIdForExpansion state. If the selected status is Accepted, it expands; otherwise, it collapses.
                            // If appProvider.isAdmin is false, it navigates to IssueDetailScreen as before.  
                            InkWell(
                              onTap: () {
                                // If admin, toggle expansion. Otherwise, navigate to detail.
                                Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (context) => IssueDetailScreen(issue: issue),
                                    ),
                                  );
                                // if (appProvider.isAdmin) {
                                //   setState(() {
                                //     _selectedIssueIdForExpansion = isExpanded ? null : issue.id;
                                //     // Reset expanded fields when collapsing or expanding a new card
                                //     if (_selectedIssueIdForExpansion == null || _selectedIssueIdForExpansion != issue.id) {
                                //       _selectedPriority = null;
                                //       _adminCommentsController.clear();
                                //     }
                                //   });
                                // } else {
                                //   Navigator.of(context).push(
                                //     MaterialPageRoute(
                                //       builder: (context) => IssueDetailScreen(issue: issue),
                                //     ),
                                //   );
                                // }
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(16.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      issue.title,
                                      // style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                                      style: Theme.of(context).textTheme.titleLarge
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'ID: ${issue.id}',
                                      // style: const TextStyle(fontSize: 12, color: Colors.grey),
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant), // Use theme color
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      issue.description.length > 100
                                          ? '${issue.description.substring(0, 100)}...'
                                          : issue.description,
                                      style: Theme.of(context).textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 8),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          'Category: ${issue.category}',
                                          // style: TextStyle(color: Colors.grey[600]),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                                        ),
                                        Expanded(
                                          child: Align(
                                            alignment: Alignment.centerRight,
                                            child: DropdownButton<String>(
                                              // value: _statuses.contains(issue.status) ? issue.status : _statuses.first,
                                              // value: issue.status,
                                              value: _statuses.contains(issue.status) ? issue.status : null, // Set initial value or null if not in list
                                              hint: Text(issue.status), // Show current status as hint if not in list
                                              icon: const Icon(Icons.arrow_drop_down),
                                              elevation: 16,
                                              // style: const TextStyle(color: Colors.deepPurple),
                                              style: TextStyle(color: Theme.of(context).colorScheme.primary),
                                              underline: Container(
                                                height: 2,
                                                // color: Colors.deepPurpleAccent,
                                                color: Theme.of(context).colorScheme.primary,
                                              ),
                                              onChanged: (String? newValue) {
                                                if (newValue != null) {
                                                  setState(() {
                                                    print('Selected new status: $newValue for issue ID: ${issue.id}');
                                                    // Only expand if 'Accepted' is chosen
                                                    if (newValue == 'Accepted') {
                                                      _selectedIssueIdForExpansion = issue.id;
                                                      // Initialize priority/comments only if expanding fresh
                                                      _selectedPriority = null; // Reset for new selection
                                                      _adminCommentsController.clear();
                                                      print("trapped in if Accepted");
                                                    } else {
                                                      // If another status is selected, collapse and update
                                                      _selectedIssueIdForExpansion = null;
                                                      _selectedPriority = null;
                                                      _adminCommentsController.clear();
                                                      _handleAdminStatusUpdate(issue, newValue);
                                                    }
                                                  });
                                                }
                                              },
                                              items: _statuses.map<DropdownMenuItem<String>>((String value) {
                                                return DropdownMenuItem<String>(
                                                  value: value,
                                                  child: Text(
                                                    value,
                                                    style: TextStyle(
                                                      //  color: _getStatusColor(value, brightness),
                                                      color: value == 'Pending' ? Colors.orange
                                                          : value == 'Verifying' ? Colors.indigo // New color
                                                              : value == 'Accepted' ? Colors.green
                                                                  : value == 'In_Progress' ? Colors.blue
                                                                      : value == 'Resolved' ? Colors.teal
                                                                          : value == 'Rejected' ? Colors.red
                                                                              : value == 'assigned_to_authority' ? Colors.purple // New color
                                                                                  : Colors.grey,
                                                      fontWeight: FontWeight.bold,
                                                    ),
                                                  ),
                                                );
                                              }).toList(),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Align(
                                      alignment: Alignment.bottomRight,
                                      child: Text(
                                        'Reported on: ${issue.reportedAt.toLocal().toString().split(' ')[0]}',
                                        // style: const TextStyle(fontSize: 12, color: Colors.grey),
                                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
          
                            // --- Expanded Content for Accepted Issues ---
                            //A conditional if (isExpanded && issue.status != 'Resolved' && issue.status != 'Rejected') block now renders the new fields only when the card is expanded (i.e., _selectedIssueIdForExpansion matches the current issue.id) and the issue is still active.
                            
                            // if (issue.status == 'Accepted') // Only show expanded fields for active issues
                            if (isExpanded && issue.status != 'Resolved' && issue.status != 'Rejected') // Only show expanded fields for active issues
                              Padding(
                                padding: const EdgeInsets.all(16.0).copyWith(top: 0), // Adjust padding
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Divider(),
                                    Text('Admin Actions:', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                                    const SizedBox(height: 8),
                                    // Priority Selector
                                    DropdownButtonFormField<String>(
                                      value: _selectedPriority,
                                      decoration: InputDecoration(
                                        labelText: 'Priority',
                                        border: OutlineInputBorder(),
                                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                        labelStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                                      ),
                                      hint: const Text('Select Priority'),
                                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface), // Use theme color
                                      dropdownColor: Theme.of(context).colorScheme.surface, // Use theme color
                                      items: const [
                                        DropdownMenuItem(value: 'Low', child: Text('Low')),
                                        DropdownMenuItem(value: 'Medium', child: Text('Medium')),
                                        DropdownMenuItem(value: 'High', child: Text('High')),
                                        DropdownMenuItem(value: 'Critical', child: Text('Critical')),
                                      ],
                                      onChanged: (String? newValue) {
                                        setState(() {
                                          _selectedPriority = newValue;
                                        });
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    // Comments Box
                                    TextFormField(
                                      controller: _adminCommentsController,
                                      decoration: InputDecoration(
                                        labelText: 'Admin Comments',
                                        border: OutlineInputBorder(),
                                        alignLabelWithHint: true,
                                        labelStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                                      ),
                                      maxLines: 3,
                                    ),
                                    const SizedBox(height: 12),
                                    // Concerned Authority (Read-Only)
                                    Text(
                                      'Concerned Authority: ${_categoryToAuthorityName[issue.category] ?? 'N/A'}',
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant), 
                                    ),
                                    const SizedBox(height: 16),
                                    // Forward to Authority Button
                                    SizedBox(
                                      width: double.infinity,
                                      child: ElevatedButton.icon(
                                        onPressed: _selectedPriority != null && _adminCommentsController.text.isNotEmpty
                                            ? () async {
                                          await _handleAdminStatusUpdate(
                                            issue,
                                            'Accepted', // Backend will convert to assigned_to_authority
                                            priority: _selectedPriority,
                                            adminComments: _adminCommentsController.text,
                                          );
                                        }
                                            : null, // Disable if priority not selected or comments empty
                                        icon: const Icon(Icons.send),
                                        label: const Text('Forward to Authority'),
                                        style: ElevatedButton.styleFrom(
                                          // backgroundColor: Colors.deepPurple,
                                          // foregroundColor: Colors.white,
                                          backgroundColor: Theme.of(context).colorScheme.primary, // Use theme primary color
                                          foregroundColor: Theme.of(context).colorScheme.onPrimary,
                                          padding: const EdgeInsets.symmetric(vertical: 12),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}