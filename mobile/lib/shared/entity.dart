// OWNER: Manager
abstract class Entity {
  String get id;
  DateTime? get deletedAt;
  Map<String, dynamic> toJson();
}
