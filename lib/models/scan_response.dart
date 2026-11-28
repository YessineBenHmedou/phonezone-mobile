class ScanResponse {
  final bool success;
  final String code;
  final bool found;
  final String type;
  final String name;
  final double price;
  final double stock;

  ScanResponse({
    required this.success,
    required this.code,
    required this.found,
    required this.type,
    required this.name,
    required this.price,
    required this.stock,
  });

  factory ScanResponse.fromJson(Map<String, dynamic> json) {
    return ScanResponse(
      success: json['success'] == true,
      code: json['code']?.toString() ?? '',
      found: json['found'] == true,
      type: json['type']?.toString() ?? 'UNKNOWN',
      name: json['name']?.toString() ?? '',
      price: (json['price'] is num) ? (json['price'] as num).toDouble() : 0.0,
      stock: (json['stock'] is num) ? (json['stock'] as num).toDouble() : 0.0,
    );
  }
}
