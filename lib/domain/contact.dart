class Contact {
  Contact({required String id, required String name})
    : id = id.trim(),
      name = name.trim() {
    if (this.id.isEmpty || this.name.isEmpty) {
      throw ArgumentError('Contact ID and name are required.');
    }
  }

  final String id;
  final String name;

  Map<String, String> toJson() => {'id': id, 'name': name};

  factory Contact.fromJson(Map<String, dynamic> json) =>
      Contact(id: json['id'] as String, name: json['name'] as String);
}
