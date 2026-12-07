import 'package:equatable/equatable.dart';

enum ProductCategory { milk, curd, paneer, ghee, butter, other }

class Product extends Equatable {
  const Product({
    required this.id,
    required this.name,
    required this.unit,
    required this.price,
    required this.category,
    this.isActive = true,
  });

  final String id;
  final String name;
  final String unit;
  final double price;
  final ProductCategory category;
  final bool isActive;

  factory Product.fromMap(Map<String, dynamic> map) {
    final catStr = (map['category'] as String?) ?? 'other';
    return Product(
      id: map['id'] as String? ?? '',
      name: map['name'] as String? ?? '',
      unit: map['unit'] as String? ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0,
      category: ProductCategory.values.firstWhere(
        (c) => c.name == catStr,
        orElse: () => ProductCategory.other,
      ),
      isActive: map['isActive'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'unit': unit,
        'price': price,
        'category': category.name,
        'isActive': isActive,
      };

  Product copyWith({
    String? name,
    String? unit,
    double? price,
    ProductCategory? category,
    bool? isActive,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      unit: unit ?? this.unit,
      price: price ?? this.price,
      category: category ?? this.category,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  List<Object?> get props => [id, name, unit, price, category, isActive];
}
