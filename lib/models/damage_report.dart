// A damage report written by a resident; saved locally as JSON.
class DamageReport {
  const DamageReport({
    required this.id,
    required this.category,
    required this.note,
    required this.createdAt,
    this.lat,
    this.lng,
    this.address,
    this.photoPaths = const [],
  });

  final String id;
  final String category;
  final String note;
  final DateTime createdAt;
  final double? lat;
  final double? lng;

  // Where the damage is, in words (found from GPS or typed by the person).
  final String? address;

  // A bare file name inside the app's own photo folder (StorageService resolves it); reports from
  // older versions hold a full path.
  final List<String> photoPaths;

  DamageReport copyWith({List<String>? photoPaths}) => DamageReport(
    id: id,
    category: category,
    note: note,
    createdAt: createdAt,
    lat: lat,
    lng: lng,
    address: address,
    photoPaths: photoPaths ?? this.photoPaths,
  );

  // Builds a report from a decoded JSON map.
  factory DamageReport.fromJson(Map<String, dynamic> json) => DamageReport(
    id: json['id'] as String,
    category: json['category'] as String,
    note: json['note'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    lat: (json['lat'] as num?)?.toDouble(),
    lng: (json['lng'] as num?)?.toDouble(),
    address: json['address'] as String?,
    // Older versions saved one photo as 'photoPath'.
    photoPaths: json['photoPaths'] == null
        ? [?json['photoPath'] as String?]
        : List<String>.from(json['photoPaths'] as List),
  );

  // Converts the report to a JSON-friendly map.
  Map<String, dynamic> toJson() => {
    'id': id,
    'category': category,
    'note': note,
    'createdAt': createdAt.toUtc().toIso8601String(),
    'lat': lat,
    'lng': lng,
    'address': address,
    'photoPaths': photoPaths,
  };
}
