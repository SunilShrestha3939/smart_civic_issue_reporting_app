// lib/screens/authority_issue_action_screen.dart
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:smart_civic_app/models/issue.dart';
import 'package:smart_civic_app/providers/app_provider.dart';
import 'package:image_picker/image_picker.dart';
import 'package:smart_civic_app/utils/constants.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';



class AuthorityIssueActionScreen extends StatefulWidget {
  final Issue issue;

  const AuthorityIssueActionScreen({super.key, required this.issue});

  @override
  State<AuthorityIssueActionScreen> createState() => _AuthorityIssueActionScreenState();
}

class _AuthorityIssueActionScreenState extends State<AuthorityIssueActionScreen> {
  late String _selectedStatus; // Local state for the dropdown
  final List<String> _availableStatuses = ['In_progress', 'Resolved']; // Statuses authorities can set
  File? _evidenceImage;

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

  // Future<void> _updateIssueStatus() async {
  //   final appProvider = Provider.of<AppProvider>(context, listen: false);
  //   bool success = await appProvider.updateIssueByAuthority(
  //     issueId: widget.issue.id,
  //     newStatus: _selectedStatus,
  //   );

  //   if (success) {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(content: Text('Issue status updated to $_selectedStatus')),
  //     );
  //     // Pop the screen after successful update
  //     Navigator.of(context).pop();
  //   } else {
  //     ScaffoldMessenger.of(context).showSnackBar(
  //       SnackBar(
  //         content: Text(appProvider.issuesErrorMessage ?? 'Failed to update issue status.'),
  //         backgroundColor: Colors.red,
  //       ),
  //     );
  //   }
  // }

  Future<void> _updateIssueStatus() async {
    final appProvider = Provider.of<AppProvider>(context, listen: false);

    if (_selectedStatus == 'Resolved') {
      if (_evidenceImage == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Please provide an evidence image for resolution.')),
        );
        return;
      }

      // Prepare multipart request
      final url = Uri.parse('${AppConstants.baseUrl}/issues/${widget.issue.id}/'); // Adjust endpoint as needed
      final token = appProvider.authToken;

      var request = http.MultipartRequest('PATCH', url);
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['status'] = 'Resolved';

      request.files.add(
        await http.MultipartFile.fromPath(
          'image_after_fix', // Backend should expect this key
          _evidenceImage!.path,
          filename: _evidenceImage!.path.split('/').last,
        ),
      );

      try {
        final streamedResponse = await request.send();
        final response = await http.Response.fromStream(streamedResponse);

        if (response.statusCode == 200 || response.statusCode == 201) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Issue marked as resolved with evidence!')),
          );
          Navigator.of(context).pop();
        } else {
          final errorData = json.decode(response.body);
          String errorMessage = errorData['detail'] ?? 'Failed to resolve issue.';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(errorMessage)),
          );
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('An error occurred: $e')),
        );
      }
    } else {
      // Existing logic for other statuses
      bool success = await appProvider.updateIssueByAuthority(
        issueId: widget.issue.id,
        newStatus: _selectedStatus,
      );
      if (success) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Issue status updated to $_selectedStatus')),
        );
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
  }

  Future<void> _pickEvidenceImage() async {
  final ImagePicker picker = ImagePicker();
  final XFile? image = await picker.pickImage(source: ImageSource.gallery);
  if (image != null) {
    setState(() {
      _evidenceImage = File(image.path);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Evidence image selected: ${image.name}')),
    );
  } else {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('No image selected.')),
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
            //for evidence
            if (_selectedStatus == 'Resolved')
              Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.camera_alt, color: Colors.blue),
                    title: Text(_evidenceImage != null ? 'Evidence Image Selected' : 'Add Evidence Image'),
                    trailing: _evidenceImage != null
                        ? Icon(Icons.check_circle, color: Colors.green)
                        : Icon(Icons.arrow_forward_ios),
                    onTap: _pickEvidenceImage,
                    tileColor: Colors.blue.withOpacity(0.05),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  if (_evidenceImage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 10.0),
                      child: Container(
                        height: 200,
                        alignment: Alignment.center,
                        child: Image.file(_evidenceImage!, width: double.infinity),
                      ),
                    ),
                ],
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