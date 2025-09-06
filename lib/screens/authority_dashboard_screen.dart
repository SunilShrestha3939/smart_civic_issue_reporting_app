// lib/screens/authority_dashboard_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_civic_app/models/issue.dart';
import 'package:smart_civic_app/providers/app_provider.dart';
import 'package:smart_civic_app/screens/issue_detail_screen.dart'; // We'll modify this for authority actions or create a new one
import 'package:smart_civic_app/screens/authority_issue_action_screen.dart'; // New screen for authority actions
import 'package:smart_civic_app/screens/login_screen.dart'; // Import the login screen for logout functionality

class AuthorityDashboardScreen extends StatefulWidget {
  const AuthorityDashboardScreen({super.key});

  @override
  State<AuthorityDashboardScreen> createState() => _AuthorityDashboardScreenState();
}

class _AuthorityDashboardScreenState extends State<AuthorityDashboardScreen> {
  late Future<void> _fetchIssuesFuture;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchIssuesFuture = _refreshIssues(); // Initial fetch
    });
  }

  Future<void> _refreshIssues() async {
    final appProvider = Provider.of<AppProvider>(context, listen: false);
    // Fetch issues specific to the authority's role and accepted status.
    // The backend is expected to handle filtering by the authority's assigned role (category)
    // and status ('assigned_to_authority' or 'Accepted' depending on your backend logic).
    // We pass authoritySpecific: true, and the backend should implicitly use the logged-in user's role.
    return appProvider.fetchIssues(authoritySpecific: true);
  }

  // Helper to get status color
  Color _getStatusColor(String status) {
    switch (status) {
      case 'Pending': return Colors.orange;
      case 'Verifying': return Colors.indigo;
      case 'Accepted': return Colors.green;
      case 'assigned_to_authority': return Colors.purple; // Authority's initial view
      case 'In_Progress': return Colors.blue;
      case 'Resolved': return Colors.teal;
      case 'Rejected': return Colors.red;
      default: return Colors.grey;
    }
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

  @override
  Widget build(BuildContext context) {
    return Consumer<AppProvider>(
      builder: (context, appProvider, child) {
        // --- Access Control for Authority Dashboard ---
        if (!appProvider.isAuthority) {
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
                    const Icon(Icons.lock, color: Colors.red, size: 60),
                    const SizedBox(height: 20),
                    const Text(
                      'Access Denied: You must be an authorized personnel to view this dashboard.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 18, color: Colors.red),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _logout,
                      child: const Text('logout'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        // --- Loading and Error Handling ---
        if (appProvider.isIssuesLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        if (appProvider.issuesErrorMessage != null) {
          return Scaffold( 
            appBar: AppBar(
            title: const Text('Authority Dashboard'),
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
                    const Icon(Icons.error_outline, color: Colors.red, size: 50),
                    const SizedBox(height: 10),
                    Text(
                      appProvider.issuesErrorMessage!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.red, fontSize: 16),
                    ),
                    const SizedBox(height: 20),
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
            title: const Text('Authority Dashboard'),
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
                  const Icon(Icons.info_outline, color: Colors.grey, size: 50),
                  const SizedBox(height: 10),
                  Text(
                    'No issues assigned to ${appProvider.currentUserRole ?? 'your department'}.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 18, color: Colors.grey),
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

        // --- Display Issues List ---
        return Scaffold( // Add Scaffold to the main return for consistent theming
          appBar: AppBar(
            title: const Text('Authority Dashboard'),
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
          body: RefreshIndicator(
            onRefresh: _refreshIssues,
            child: ListView.builder(
              itemCount: appProvider.issues.length,
              itemBuilder: (context, index) {
                final issue = appProvider.issues[index];
                return Card(
                  margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  elevation: 3,
                  child: InkWell(
                    onTap: () {
                      // Navigate to the IssueActionScreen (to be created/modified)
                      // This screen will allow the authority to change status
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => AuthorityIssueActionScreen(issue: issue),
                        ),
                      ).then((_) {
                        // Refresh issues when returning from the action screen
                        _refreshIssues();
                      });
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            issue.title,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'ID: ${issue.id}',
                            style: const TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            issue.description.length > 100
                                ? '${issue.description.substring(0, 100)}...'
                                : issue.description,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Status: ${issue.status}',
                                    style: TextStyle(
                                      color: _getStatusColor(issue.status),
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (issue.priority != null) // Display priority if available
                                    Text(
                                      'Priority: ${issue.priority}',
                                      style: TextStyle(
                                        color: Colors.deepOrange, // Example color for priority
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                ],
                              ),
                              Text('Category: ${issue.category}', style: TextStyle(color: Colors.grey[600])),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Align(
                            alignment: Alignment.bottomRight,
                            child: Text(
                              'Reported on: ${issue.reportedAt.toLocal().toString().split(' ')[0]}',
                              style: const TextStyle(fontSize: 12, color: Colors.grey),
                            ),
                          ),
                          // Display admin comments if they exist
                          if (issue.adminComments != null && issue.adminComments!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: Text(
                                'Admin Comments: ${issue.adminComments}',
                                style: const TextStyle(fontSize: 13, fontStyle: FontStyle.italic, color: Colors.blueGrey),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }
}