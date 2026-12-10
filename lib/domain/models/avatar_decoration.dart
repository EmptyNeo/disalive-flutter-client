import 'package:disalive/data/network/domain.dart';
import 'package:disalive/presentation/utils/data_parser.dart';
import 'package:equatable/equatable.dart';

class AvatarDecoration extends Equatable {
  const AvatarDecoration({
    required this.id,
    required this.name,
    this.description,
    this.pathImage,
    this.category = 'general',
    this.isFree = true,
    this.sortOrder = 0,
  });

  final int id;
  final String name;
  final String? description;
  final String? pathImage;
  final String category;
  final bool isFree;
  final int sortOrder;

  factory AvatarDecoration.fromMap(Map<String, dynamic> map) {
    return AvatarDecoration(
      id: DataParser.parseInt(map['id']) ?? 0,
      name: (map['name'] ?? '').toString(),
      description: map['description']?.toString(),
      pathImage: (map['pathImage'] ?? map['path_image'])?.toString(),
      category: (map['category'] ?? 'general').toString(),
      isFree: DataParser.parseBool(map['isFree'] ?? map['is_free']) ?? true,
      sortOrder: DataParser.parseInt(map['sortOrder'] ?? map['sort_order']) ?? 0,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    if (description != null) 'description': description,
    if (pathImage != null) 'pathImage': pathImage,
    'category': category,
    'isFree': isFree,
    'sortOrder': sortOrder,
  };

  String? get imageUrl {
    final path = pathImage?.trim();
    if (path == null || path.isEmpty) return null;
    final resolved = Domain.resolveImageUrl(path);
    return resolved.isEmpty ? null : resolved;
  }

  @override
  List<Object?> get props => [
    id,
    name,
    description,
    pathImage,
    category,
    isFree,
    sortOrder,
  ];
}
