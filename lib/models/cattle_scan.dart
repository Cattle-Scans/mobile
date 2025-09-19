class CattleScan {
  final String id;
  final String imageUrl;
  final List<Prediction> aiPrediction;
  final bool flaggedForInspection;
  final DateTime createdAt;
  final String? confirmedBreed;
  final String? comment;

  CattleScan({
    required this.id,
    required this.imageUrl,
    required this.aiPrediction,
    required this.flaggedForInspection,
    required this.createdAt,
    this.confirmedBreed,
    this.comment,
  });

  factory CattleScan.fromJson(Map<String, dynamic> json) {
    return CattleScan(
      id: json['id'] as String,
      imageUrl: json['image_url'] as String,
      aiPrediction: (json['ai_prediction'] as List)
          .map((p) => Prediction.fromJson(p))
          .toList(),
      flaggedForInspection: json['flagged_for_inspection'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      confirmedBreed: json['confirmed_breed'] as String?,
      comment: json['comment'] as String?,
    );
  }
}

class Prediction {
  final String label;
  final double confidence;

  Prediction({required this.label, required this.confidence});

  factory Prediction.fromJson(Map<String, dynamic> json) {
    return Prediction(
      label: json['label'] as String,
      confidence: (json['confidence'] as num).toDouble(),
    );
  }
}
