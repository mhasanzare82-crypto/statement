class Dataset {
  const Dataset({required this.id, required this.name, required this.createdAt, this.description});
  final String id;
  final String name;
  final DateTime createdAt;
  final String? description;
}
