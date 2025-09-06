// This class will hold the state we want to manage and notify listeners when it changes. 

import 'dart:async'; // For Future and async/await
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http; // Import http
import 'dart:convert'; // For JSON decoding
import 'package:smart_civic_app/utils/constants.dart'; // Import AppConstants
import 'package:smart_civic_app/models/user.dart'; // Import User model
import 'package:smart_civic_app/models/issue.dart'; // Import Issue model
import 'package:smart_civic_app/services/notification_service.dart';

class AppProvider with ChangeNotifier { // ChangeNotifier is a mixin that provides the notifyListeners method

  final NotificationService _notificationService;

  // Private variables to holding state
  int _counter = 0;
  ThemeMode _themeMode = ThemeMode.light;

  String? _authToken; 
  bool _isLoggedIn = false;

  bool _forcedLogout = false; // Track if a forced logout is needed 
  bool _isInitialized = false; // Track if the provider has been initialized

  User? _currentUser; // Current user object
  bool _isAdmin = false; // track if the user is an admin

  List<Issue> _issues = []; // List to store fetched issues
  bool _isIssuesLoading = false; // Loading state for issues
  String? _issuesErrorMessage; // Error message for issues fetching

  Timer? _pollingTimer;
  Map<String, String> _issueStatusCache = {};

  // getters 
  int get counter => _counter;
  ThemeMode get themeMode => _themeMode;
  String? get authToken => _authToken;
  bool get isLoggedIn => _isLoggedIn;

  bool get forcedLogout => _forcedLogout; 
  bool get isInitialized => _isInitialized; 

  User? get currentUser => _currentUser;
  bool get isAdmin => _isAdmin;
  bool get isAuthenticated => _authToken != null;
  // bool get isAdmin => _currentUser?.isStaff ?? false; // Uses the isStaff from the User model
  bool get isAuthority => _currentUser?.isAuthority ?? false; // New getter for authority status
  String? get currentUserRole => _currentUser?.role;

  // List<Issue> get issues => _issues; // Getter for issues
  List<Issue> get issues => [..._issues]; // Return a copy to prevent external modification
  bool get isIssuesLoading => _isIssuesLoading; // Getter for loading state
  String? get issuesErrorMessage => _issuesErrorMessage; // Getter for error message

  AppProvider(this._notificationService) {
    _loadAuthToken(); //checks if a token exists from a previous session.
  }

  // Method to load the token from SharedPreferences
  Future<void> _loadAuthToken() async {
    //SharedPreferences.getInstance(): Asynchronously gets an instance of SharedPreferences, which is used for simple key-value storage locally on the device.
    final prefs = await SharedPreferences.getInstance();
    _authToken = prefs.getString('auth_token');
    _isLoggedIn = _authToken != null;

    if (_isLoggedIn) {
      await fetchUserDetails(); // Fetch user details if already logged in
      _startPolling();
    }

    _isInitialized = true; // token check completed to ensure that SplashScreen waits until fetchUserDetails is done.
    notifyListeners(); // Notify listeners of initial state
  }

  // Method to save the token
  Future<void> saveAuthToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('auth_token', token);
    _authToken = token;
    _isLoggedIn = true;

    await fetchUserDetails(); // Fetch user details after saving token
    _startPolling(); // Start polling for issue updates
    notifyListeners();
  }

  // Method to clear the token (logout)
  Future<void> clearAuthToken({bool forceLogout = false}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('auth_token');
    _authToken = null;

    _isLoggedIn = false;
    _isAdmin = false;

    _currentUser = null;
    _issues = [];
    _issueStatusCache.clear(); // Clear polling cache
    _pollingTimer?.cancel();
    _forcedLogout = forceLogout;

    notifyListeners();
  }

  // New method to fetch current user details (including admin status, authority status, and role)
  Future<void> fetchUserDetails() async {
    if (_authToken == null) {
      _currentUser = null;
      _isAdmin = false;
      
      notifyListeners();
      return;
    }

    try {
      print('Fetching user details with token: $_authToken');
      print('Fetching user details from: ${AppConstants.baseUrl}/user/');

      final url = Uri.parse('${AppConstants.baseUrl}/user/');
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken', // Assuming Token authentication
        },
      );

      print('Response status (User): ${response.statusCode}');

      if (response.statusCode == 200) {
        print('User details fetched successfully: ${response.body}');
        final List<dynamic> responseList = json.decode(response.body);
       if (responseList.isNotEmpty) {
        final Map<String, dynamic> userJson = responseList[0];  // Use the first user
        _currentUser = User.fromJson(userJson);
        print('User: ${_currentUser?.username}, Admin: ${isAdmin}, Authority: ${isAuthority}, Role: ${currentUserRole}');

        _isAdmin = _currentUser!.isStaff;

        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_data', json.encode(_currentUser!.toJson()));
        await prefs.setInt('user_id', _currentUser!.id);
        // await prefs.setBool('is_admin', _isAdmin);
      } // Set admin status based on is_staff flag

        print(_isAdmin ? '###User is an admin' : '###User is not an admin');


      } else if (response.statusCode == 401) {
        // Token invalid or expired, force logout
        await clearAuthToken(forceLogout: true);
      } else {
        print('Failed to fetch user details: ${response.statusCode} ${response.body}');
        _currentUser = null;
        _isAdmin = false;
        // Optionally, handle specific errors here
      }
    } catch (e) {
      print('Error fetching user details: $e');
      _currentUser = null;
      _isAdmin = false;
      // Handle network errors
    }
    notifyListeners(); // Notify after user details are loaded/updated
  }

  // methods to modify state and notify listeners
  void incrementCounter() {
    _counter++;
    notifyListeners(); // provided by [ChangeNotifier], tells all registered listeners (widgets using this provider) that something has changed, prompting them to rebuild.
  }

  void toggleTheme() {
    _themeMode = _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners(); // Notify all widgets listening to this provider
  }

  // --- Modified fetchIssues to handle new authoritySpecific filter ---
  // {
  //   String? status, bool userSpecific = false, bool authoritySpecific = false, 
  // }
  Future<void> fetchIssues({String? status, bool? userSpecific, bool? authoritySpecific}) async {
    if (_authToken == null) {
      _issuesErrorMessage = 'Not authenticated. Please log in.';
      _issues = [];
      notifyListeners();
      return;
    }

    _isIssuesLoading = true;
    _issuesErrorMessage = null;
    notifyListeners(); // Notify listeners that loading has started ie show a loading spinner

    try {
      String url = '${AppConstants.baseUrl}/issues/';
        Map<String, String> queryParams = {}; //map to hold query parameters

      if (status != null && status.isNotEmpty) {
        queryParams['status'] = status;
      }
      if (userSpecific == true) {
        queryParams['user_specific'] = 'true'; 
      }
      if (authoritySpecific == true) {
        queryParams['authority_specific'] = 'true';
        // If backend needs the authority's role for filtering, add it here
        if (currentUserRole != null && currentUserRole!.isNotEmpty) {
          // queryParams['category'] = currentUserRole!; // Assuming backend filters by 'category' for authority
          queryParams['role'] = currentUserRole!; // Assuming backend filters by 'category' for authority
        }
      }

      //url += '?${queryParams.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';: This line correctly constructs the URL with query parameters. 
      //Uri.encodeQueryComponent is important to handle special characters in parameter values.
      // it wraps all query parameters into a single string, ensuring that the URL is properly formatted. like ?status=open&user_specific=true
      if (queryParams.isNotEmpty) {
        // final uri = Uri.parse('${AppConstants.baseUrl}/issues/').replace(queryParameters: queryParams);
        // url += '?${Uri.encodeQueryComponent(queryParams.entries.map((e) => '${e.key}=${e.value}').join('&'))}';
        url += '?${queryParams.entries.map((e) => '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}').join('&')}';

      }

      print('Fetching issues from URL: $url'); // Debugging log
      
      final response = await http.get(
        Uri.parse(url),
        headers: {
          'Content-Type': 'application/json', // so that server knows we are sending JSON
          'Authorization': 'Bearer $_authToken', // Authorization header with the token, for user authentication
        },
      );

      print('Response status (Issues): ${response.statusCode}'); // Debugging log

      if (response.statusCode == 200) {
        
        print('Issues fetched successfully: ${response.body}'); // Debugging log
        
        // final Map<String, dynamic> responseData = json.decode(response.body);  // parse the JSON response body into a List of dynamic objects
        // responseData.map((json) => Issue.fromJson(json)).toList(): It iterates through each JSON object in the list, uses our Issue.fromJson factory constructor to convert it into an Issue object, and then collects all these Issue objects into a List<Issue>.

        final List<dynamic> issuesJson = json.decode(response.body);
        _issues = issuesJson.map((json) => Issue.fromJson(json)).toList();
        _issuesErrorMessage = null;

        // --- NEW: Populate cache for user-specific issues upon initial fetch ---
        if (userSpecific == true) {
          _issueStatusCache.clear(); // Clear existing cache
          for (var issue in _issues) {
            _issueStatusCache[issue.id] = issue.status;
          }
          print('Initial _issueStatusCache populated for user-specific issues.');
        }

        
      } else if (response.statusCode == 401) {
        _issuesErrorMessage = 'Unauthorized. Please log in again.';
        _issues = [];
        // Optionally, force logout if token is invalid
        await clearAuthToken(forceLogout: true);
      } else {
        final errorData = json.decode(response.body);
        _issuesErrorMessage = 'Failed to load issues: ${errorData['detail'] ?? response.statusCode}';
        _issues = [];
      }
    } catch (e) {
      _issuesErrorMessage = 'Network error: $e';
      _issues = [];
    } finally {
      _isIssuesLoading = false;
      notifyListeners(); // ensure the UI updates regardless of success or failure.
    }
  }

  //fetch issue by ID
  Future<Issue?> fetchIssueById(String issueId) async {
  if (_authToken == null) {
    _issuesErrorMessage = 'Not authenticated. Please log in.';
    notifyListeners();
    return null;
  }

  try {
    final url = Uri.parse('${AppConstants.baseUrl}/issues/$issueId/');
    print('Fetching issue details from: $url');

    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $_authToken',
      },
    );

    print('Response status (Fetch issue by ID): ${response.statusCode}');

    if (response.statusCode == 200) {
      print('Issue fetched successfully: ${response.body}');
      final Map<String, dynamic> issueJson = json.decode(response.body);
      final issue = Issue.fromJson(issueJson);
      return issue;
    } else if (response.statusCode == 401) {
      _issuesErrorMessage = 'Unauthorized. Please log in again.';
      await clearAuthToken(forceLogout: true);
      notifyListeners();
      return null;
    } else {
      final errorData = json.decode(response.body);
      _issuesErrorMessage = 'Failed to load issue: ${errorData['detail'] ?? response.statusCode}';
      notifyListeners();
      return null;
    }
  } catch (e) {
    _issuesErrorMessage = 'Network error: $e';
    notifyListeners();
    return null;
  }
}

  // Day 12: New method to update issue status for admin dashboard
  // Future<bool> updateIssueStatus(String issueId, String newStatus) async {
  //   if (_authToken == null || !_isAdmin) { // Only allow admin to update
  //     _issuesErrorMessage = 'Access denied. You must be an administrator and logged in to update status.';
  //     notifyListeners();
  //     return false;
  //   }

  //   print('Updating issue $issueId status to $newStatus'); // Debugging log

  //   final url = Uri.parse('${AppConstants.baseUrl}/issues/$issueId/');
  //   try {
  //     final response = await http.patch( // Use PATCH for partial update
  //       url,
  //       headers: {
  //         'Content-Type': 'application/json',
  //         'Authorization': 'Bearer $_authToken',
  //       },
  //       body: json.encode({'status': newStatus}),
  //     );

  //     if (response.statusCode == 200) {
  //       // Find the issue in the current list and update its status locally
  //       // This avoids a full re-fetch which is more efficient.
  //       // indexWhere returns the index of the first match or -1 if not found.
  //       int index = _issues.indexWhere((issue) => issue.id == issueId);
  //       if (index != -1) {  
  //         final updatedIssue = Issue.fromJson(json.decode(response.body));
  //         _issues[index] = updatedIssue;

  //         // Trigger notification for the user whose issue status changed
  //         // We need the original issue title for the notification
  //         final originalIssueTitle = _issues[index].title; // Get the title from the updated issue

  //         await _notificationService.showIssueStatusNotification(
  //           issueId: issueId,
  //           issueTitle: originalIssueTitle,
  //           newStatus: newStatus,
  //         );
  //       }
  //       notifyListeners(); // Notify UI that a specific issue might have changed
  //       return true;
  //     } else if (response.statusCode == 401 || response.statusCode == 403) { // 403 Forbidden for insufficient permissions
  //       _issuesErrorMessage = 'Unauthorized to update status. Please log in as an administrator.';
  //       await clearAuthToken(forceLogout: true); // Token invalid or not admin, force logout
  //       notifyListeners();
  //       return false;
  //     } else {
  //       final errorData = json.decode(response.body);
  //       _issuesErrorMessage = 'Failed to update status: ${errorData['detail'] ?? response.statusCode}';
  //       notifyListeners();
  //       return false;
  //     }
  //   } catch (e) {
  //     _issuesErrorMessage = 'Network error during status update: $e';
  //     notifyListeners();
  //     return false;
  //   }
  // }



  // --- Modify updateIssueStatus / updateIssueGeneralStatus ---
  // Renamed to `updateIssueGeneralStatus` to reflect its general nature.
  // This method can still handle simple status changes.
  // For Admin-specific updates (like 'accepted' with priority/comments) use `updateIssueByAdmin`.
  // For Authority-specific updates ('inProgress', 'resolved') use `updateIssueByAuthority`.
  Future<bool> updateIssueGeneralStatus(String issueId, String newStatus) async {
    if (_authToken == null) {
      _issuesErrorMessage = 'Not authenticated. Please log in.';
      notifyListeners();
      return false;
    }

    print('Updating issue $issueId status to $newStatus via updateIssueGeneralStatus');

    final url = Uri.parse('${AppConstants.baseUrl}/issues/$issueId/');
    try {
      final response = await http.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken',
        },
        body: json.encode({'status': newStatus}),
      );

      if (response.statusCode == 200) {
        final updatedIssue = Issue.fromJson(json.decode(response.body));
        int index = _issues.indexWhere((issue) => issue.id == issueId);
        if (index != -1) {
          _issues[index] = updatedIssue;

          // Trigger notification for the user whose issue status changed
          // This notification is still triggered by AppProvider.
          await _notificationService.showIssueStatusNotification(
            issueId: issueId,
            issueTitle: updatedIssue.title, // Use updatedIssue title
            newStatus: newStatus,
          );
        }
        notifyListeners();
        return true;
      } else if (response.statusCode == 401) {
        _issuesErrorMessage = 'Unauthorized to update status. Please log in again.';
        await clearAuthToken(forceLogout: true);
        notifyListeners();
        return false;
      } else {
        final errorData = json.decode(response.body);
        _issuesErrorMessage = 'Failed to update status: ${errorData['detail'] ?? response.statusCode}';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _issuesErrorMessage = 'Network error during status update: $e';
      notifyListeners();
      return false;
    }
  }

  // --- NEW Method: updateIssueByAdmin ---
  Future<bool> updateIssueByAdmin({
    required String issueId,
    required String newStatus, // Expected: 'verifying', 'accepted', 'rejected'
    String? priority, // Optional: only relevant if newStatus is 'accepted'
    String? adminComments, // Optional: only relevant if newStatus is 'accepted'
  }) async {
    if (_authToken == null || !isAdmin) { // Ensure only admins can use this
      _issuesErrorMessage = 'Access denied. You must be an administrator and logged in.';
      notifyListeners();
      return false;
    }

    print('Admin updating issue $issueId to status: $newStatus, priority: $priority, comments: $adminComments');

    final url = Uri.parse('${AppConstants.baseUrl}/issues/$issueId/');
    try {
      final Map<String, dynamic> body = {'status': newStatus};
      if (newStatus == 'Accepted') {
        if (priority != null) {
          body['priority'] = priority;
        }
        if (adminComments != null) {
          body['admin_comments'] = adminComments;
        }
        // Backend will handle setting `assigned_to` and potentially changing status
        // to `assigned_to_authority` after processing 'accepted'.
      }

      final response = await http.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken',
        },
        body: json.encode(body),
      );

      print('Admin update response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final updatedIssue = Issue.fromJson(json.decode(response.body));

        // Update the issue in the local _issues list
        int index = _issues.indexWhere((issue) => issue.id == issueId);
        if (index != -1) {
          _issues[index] = updatedIssue;

          // Trigger notification for the user whose issue status changed
          await _notificationService.showIssueStatusNotification(
            issueId: issueId,
            issueTitle: updatedIssue.title,
            newStatus: updatedIssue.status, // Use the actual status from backend response
          );
        }
        _issuesErrorMessage = null;
        notifyListeners();
        return true;
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        _issuesErrorMessage = 'Unauthorized to update status. Please log in as an administrator.';
        await clearAuthToken(forceLogout: true);
        notifyListeners();
        return false;
      } else {
        final errorData = json.decode(response.body);
        _issuesErrorMessage = 'Failed to update issue: ${errorData['detail'] ?? response.statusCode}';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _issuesErrorMessage = 'Network error during admin issue update: $e';
      notifyListeners();
      return false;
    }
  }

  // --- NEW Method: updateIssueByAuthority ---
  Future<bool> updateIssueByAuthority({
    required String issueId,
    required String newStatus, // Expected: 'inProgress' or 'resolved'
  }) async {
    if (_authToken == null || !isAuthority) { // Ensure only authorities can use this
      _issuesErrorMessage = 'Access denied. You must be an authority user and logged in.';
      notifyListeners();
      return false;
    }

    print('Authority updating issue $issueId to status: $newStatus');

    final url = Uri.parse('${AppConstants.baseUrl}/issues/$issueId/');
    try {
      final response = await http.patch(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken',
        },
        body: json.encode({'status': newStatus}),
      );

      print('Authority update response status: ${response.statusCode}');

      if (response.statusCode == 200) {
        final updatedIssue = Issue.fromJson(json.decode(response.body));

        // Update the issue in the local _issues list
        int index = _issues.indexWhere((issue) => issue.id == issueId);
        if (index != -1) {
          _issues[index] = updatedIssue;

          // Trigger notification for the user whose issue status changed
          await _notificationService.showIssueStatusNotification(
            issueId: issueId,
            issueTitle: updatedIssue.title,
            newStatus: updatedIssue.status, // Use the actual status from backend response
          );
        }
        _issuesErrorMessage = null;
        notifyListeners();
        return true;
      } else if (response.statusCode == 401 || response.statusCode == 403) {
        _issuesErrorMessage = 'Unauthorized to update status. Please log in as an authority.';
        await clearAuthToken(forceLogout: true);
        notifyListeners();
        return false;
      } else {
        final errorData = json.decode(response.body);
        _issuesErrorMessage = 'Failed to update issue: ${errorData['detail'] ?? response.statusCode}';
        notifyListeners();
        return false;
      }
    } catch (e) {
      _issuesErrorMessage = 'Network error during authority issue update: $e';
      notifyListeners();
      return false;
    }
  }

  // --- Polling Logic (Re-instated and updated for AppProvider) ---
  void _startPolling() {
    _pollingTimer?.cancel(); // Cancel any existing timer
    // Start polling only if authenticated
    if (isAuthenticated) { // Check isAuthenticated from AppProvider
      // Polling for user's own issues to check for status changes
      _pollingTimer = Timer.periodic(const Duration(seconds: 30), (_) => _pollForUserIssueStatusChanges());
      print('Polling started from AppProvider.');
    }
  }

  //fetches user_specific=true issues to update the cache and trigger notifications.
  Future<void> _pollForUserIssueStatusChanges() async {
    if (!isAuthenticated || _currentUser == null) {
      _pollingTimer?.cancel();
      print('Polling stopped from AppProvider: Not authenticated or no current user.');
      return;
    }
    print('Polling check for user issue status at ${DateTime.now()} from AppProvider');

    try {
      // Fetch ONLY current user's reported issues for status checking
      final url = Uri.parse('${AppConstants.baseUrl}/issues/?user_specific=true');
      final response = await http.get(
        url,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_authToken',
        },
      );

      if (response.statusCode == 200) {
        final List<dynamic> issueData = json.decode(response.body);
        final List<Issue> currentUserReportedIssues = issueData.map((json) => Issue.fromJson(json)).toList();

        // Compare with cache and trigger notifications
        for (var issue in currentUserReportedIssues) {
          final previousStatus = _issueStatusCache[issue.id];

          if (previousStatus != null && previousStatus != issue.status) {
            print('Status changed for ${issue.id} from $previousStatus to ${issue.status} (detected by polling)');
            await _notificationService.showIssueStatusNotification(
              issueId: issue.id,
              issueTitle: issue.title,
              newStatus: issue.status,
            );
            print('Notification triggered for issue ID: ${issue.id}');
          }
          _issueStatusCache[issue.id] = issue.status; // Update cache
        }
        // Remove issues from cache that are no longer in the fetched list
        _issueStatusCache.keys.toList().forEach((cachedIssueId) {
          if (!currentUserReportedIssues.any((issue) => issue.id == cachedIssueId)) {
            _issueStatusCache.remove(cachedIssueId);
          }
        });

      } else if (response.statusCode == 401) {
        await clearAuthToken(forceLogout: true); // Force logout if token is invalid during polling
      } else {
        print('Polling failed to fetch user issues: ${response.statusCode}');
      }
    } catch (e) {
      print('Polling network error: $e');
    }
  }


  @override
  void dispose() {
    _pollingTimer?.cancel(); // Cancel polling timer on dispose
    super.dispose();
  }

}
