// HOME GROUP MODEL
class HomeGroup {
  final String id;
  final String name;
  final String location;

  const HomeGroup({
    this.id = '',
    required this.name,
    required this.location,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! HomeGroup || runtimeType != other.runtimeType) {
      return false;
    }
    if (id.isNotEmpty && other.id.isNotEmpty) {
      return id == other.id;
    }
    return name == other.name && location == other.location;
  }

  @override
  int get hashCode {
    if (id.isNotEmpty) return id.hashCode;
    return Object.hash(name, location);
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'location': location,
    };
  }

  factory HomeGroup.fromJson(Map<String, dynamic> json) {
    return HomeGroup(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      location: json['location'] as String? ?? '',
    );
  }
}
