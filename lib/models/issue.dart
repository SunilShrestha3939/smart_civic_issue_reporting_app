// lib/models/issue.dart

class Issue {
  final String id;
  final String title;
  final String description;
  final String category;
  final String status;
  final String? imageUrl; // Optional image URL
  final String? evidenceImageUrl;

  final double latitude; // Optional latitude
  final double longitude; // Optional longitude
  final DateTime reportedAt;
  final int? reportedBy;

  final int? assignedTo; // User ID of the assigned authority
  final String? priority; // e.g., 'Low', 'Medium', 'High', 'Critical'
  final String? adminComments;

  Issue({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.status,
    this.imageUrl,
    this.evidenceImageUrl,
    required this.latitude,
    required this.longitude,
    required this.reportedAt,
    this.reportedBy,

    this.assignedTo, // Add to constructor
    this.priority, // Add to constructor
    this.adminComments, // Add to constructor
  });

  // Factory constructor to create an Issue from a JSON map (useful for backend integration later)
  // backend bata aako data lai parse into Issue object
  // This is a factory constructor. It's used to create an Issue object from a Map (typically parsed from a JSON response from your backend).
  factory Issue.fromJson(Map<String, dynamic> json) {
  return Issue(
    id: json['id'].toString(), // Convert int to String
    title: json['title'] ?? 'No Title', 
    description: json['description'] ?? '',
    category: json['issue_type'] ?? 'General', // Use issue_type as category fallback
    status: json['status'] ?? 'Pending',
    imageUrl: json['image'] ?? '',
    evidenceImageUrl: json['image_after_fix'] ?? '' ,
    latitude: double.tryParse(json['latitude'].toString()) ?? 0.0,
    longitude: double.tryParse(json['longitude'].toString()) ?? 0.0,
    reportedAt: DateTime.tryParse(json['created_at'] ?? '') ?? DateTime.now(),
    // reportedBy: json['reported_by'] is int ? json['reported_by'] : null,
    reportedBy: json['reported_by'] != null ? int.tryParse(json['reported_by'].toString()) : null,
 // Debugging line to see the JSON being parsed

    assignedTo: json['assigned_to'] != null ? int.tryParse(json['assigned_to'].toString()) : null,
    priority: json['priority'] as String?,
    adminComments: json['admin_comments'] as String?,
  );
}
  
  // Method to convert Issue to JSON map (useful for backend integration later)
  // Issue object lai JSON map ma convert garne
  // Converts an Issue object back into a Map, which is useful when sending data to your backend.
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category,
      'status': status,
      'image_url': imageUrl,
      'evidence_image_url': evidenceImageUrl,
      'latitude': latitude,
      'longitude': longitude,
      'reported_at': reportedAt.toIso8601String(),
      'reported_by': reportedBy,

      'assigned_to': assignedTo,
      'priority': priority,
      'admin_comments': adminComments,
    };
  }
}