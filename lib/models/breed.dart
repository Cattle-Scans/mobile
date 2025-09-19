class Breed {
  final String id;
  final String name;
  final String species;
  final String? origin;
  final String status;
  final String? description;
  final List<String>? keyCharacteristics;
  final String? nativeRegion;
  final double? avgMilkYieldMin;
  final double? avgMilkYieldMax;
  final String? milkYieldUnit;
  final double? avgBodyWeightMin;
  final double? avgBodyWeightMax;
  final String? bodyWeightUnit;
  final String? adaptability;
  final String temperament;
  final String conservationStatus;
  final String? stockImgUrl;

  Breed({
    required this.id,
    required this.name,
    required this.species,
    this.origin,
    required this.status,
    this.description,
    this.keyCharacteristics,
    this.nativeRegion,
    this.avgMilkYieldMin,
    this.avgMilkYieldMax,
    this.milkYieldUnit,
    this.avgBodyWeightMin,
    this.avgBodyWeightMax,
    this.bodyWeightUnit,
    this.adaptability,
    required this.temperament,
    required this.conservationStatus,
    this.stockImgUrl,
  });

  factory Breed.fromJson(Map<String, dynamic> json) {
    return Breed(
      id: json['id'] as String,
      name: json['name'] as String,
      species: json['species'] as String,
      origin: json['origin'] as String?,
      status: json['status'] as String,
      description: json['description'] as String?,
      keyCharacteristics: (json['key_characteristics'] as List?)
          ?.map((k) => k as String)
          .toList(),
      nativeRegion: json['native_region'] as String?,
      avgMilkYieldMin: (json['avg_milk_yield_min'] as num?)?.toDouble(),
      avgMilkYieldMax: (json['avg_milk_yield_max'] as num?)?.toDouble(),
      milkYieldUnit: json['milk_yield_unit'] as String?,
      avgBodyWeightMin: (json['avg_body_weight_min'] as num?)?.toDouble(),
      avgBodyWeightMax: (json['avg_body_weight_max'] as num?)?.toDouble(),
      bodyWeightUnit: json['body_weight_unit'] as String?,
      adaptability: json['adaptability'] as String?,
      temperament: json['temperament'] as String,
      conservationStatus: json['conservation_status'] as String,
      stockImgUrl: json['stock_img_url'] as String?,
    );
  }
}
