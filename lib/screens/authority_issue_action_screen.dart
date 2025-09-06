// lib/screens/authority_issue_action_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_civic_app/models/issue.dart';
import 'package:smart_civic_app/providers/app_provider.dart';

class AuthorityIssueActionScreen extends StatefulWidget {
  final Issue issue;

  const AuthorityIssueActionScreen({super.key, required this.issue});

  @override
  State<AuthorityIssueActionScreen> createState() => _AuthorityIssueActionScreenState();
}

class _AuthorityIssueActionScreenState extends State<AuthorityIssueActionScreen> {
  late String _selectedStatus; // Local state for the dropdown
  final List<String> _availableStatuses = ['In_progress', 'Resolved']; // Statuses authorities can set

  @override
  void initState() {
    super.initState();
    // Initialize selected status based on current issue status, or default to 'In_Progress'
    // Ensure the current issue status is one of the available statuses for authorities
    if (_availableStatuses.contains(widget.issue.status)) {
      _selectedStatus = widget.issue.status;
    } else {
      // Default for newly assigned issues
      _selectedStatus = 'In_progress';
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'In_progress': return Colors.blue;
      case 'Resolved': return Colors.teal;
      default: return Colors.grey;
    }
  }

  Future<void> _updateIssueStatus() async {
    final appProvider = Provider.of<AppProvider>(context, listen: false);
    bool success = await appProvider.updateIssueByAuthority(
      issueId: widget.issue.id,
      newStatus: _selectedStatus,
    );

    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Issue status updated to $_selectedStatus')),
      );
      // Pop the screen after successful update
      Navigator.of(context).pop();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(appProvider.issuesErrorMessage ?? 'Failed to update issue status.'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appProvider = Provider.of<AppProvider>(context);

    // Basic access check (though the parent screen should largely handle this)
    if (!appProvider.isAuthority) {
      return Scaffold(
        appBar: AppBar(title: const Text('Access Denied')),
        body: const Center(child: Text('You are not authorized to view this page.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Manage Issue'),
        backgroundColor: Colors.blue,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.issue.title,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              'ID: ${widget.issue.id}',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 5),
            Text(
              'Category: ${widget.issue.category}',
              style: const TextStyle(fontSize: 16, color: Colors.grey),
            ),
            const SizedBox(height: 5),
            Row(
              children: [
                const Text(
                  'Current Status: ',
                  style: TextStyle(fontSize: 16),
                ),
                Text(
                  widget.issue.status,
                  style: TextStyle(
                    fontSize: 16,
                    color: _getStatusColor(widget.issue.status),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            if (widget.issue.priority != null)
              Text(
                'Priority: ${widget.issue.priority}',
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.deepOrange,
                  fontWeight: FontWeight.bold,
                ),
              ),
            const SizedBox(height: 15),
            const Text(
              'Description:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 5),
            Text(
              widget.issue.description,
              style: const TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 20),
            // Display Admin Comments if available
            if (widget.issue.adminComments != null && widget.issue.adminComments!.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Admin Comments:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    widget.issue.adminComments!,
                    style: const TextStyle(fontSize: 16, fontStyle: FontStyle.italic, color: Colors.blueGrey),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            // Image, if available (re-using from IssueDetailScreen)
            if (widget.issue.imageUrl != null && widget.issue.imageUrl!.isNotEmpty)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Attached Photo:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Image.network(
                    widget.issue.imageUrl!,
                    height: 200,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        height: 200,
                        color: Colors.grey[300],
                        child: const Center(
                          child: Text('Image not available or failed to load',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            // Location, if available
            if (widget.issue.latitude != null && widget.issue.longitude != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Location:',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Latitude: ${widget.issue.latitude!.toStringAsFixed(6)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  Text(
                    'Longitude: ${widget.issue.longitude!.toStringAsFixed(6)}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            Text(
              'Reported On: ${widget.issue.reportedAt.toLocal().toString().split('.')[0]}',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            Text(
              'Reported By: ${widget.issue.reportedBy ?? 'Unknown'}',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 20),

            // --- Authority Action Section ---
            const Text(
              'Update Issue Status:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              value: _selectedStatus,
              decoration: InputDecoration(
                labelText: 'Status',
                border: const OutlineInputBorder(),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: _getStatusColor(_selectedStatus), width: 2),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: BorderSide(color: _getStatusColor(_selectedStatus), width: 2),
                ),
              ),
              items: _availableStatuses.map((String status) {
                return DropdownMenuItem<String>(
                  value: status,
                  child: Text(
                    status.replaceAll('_', ' '), // Make 'In_Progress' -> 'In Progress' for display
                    style: TextStyle(color: _getStatusColor(status)),
                  ),
                );
              }).toList(),
              onChanged: (String? newValue) {
                if (newValue != null) {
                  setState(() {
                    _selectedStatus = newValue;
                  });
                }
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _updateIssueStatus,
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('Update Status'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  textStyle: const TextStyle(fontSize: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}