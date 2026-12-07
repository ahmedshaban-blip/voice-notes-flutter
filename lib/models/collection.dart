import 'dart:math';

import 'package:flutter/foundation.dart';

/// A folder of notes. Every note belongs to at most one collection, and a note
/// with no collection is not lost: it shows under "No collection".
@immutable
class Collection {
  const Collection({
    required this.id,
    required this.name,
    required this.created,
  });

  final String id;
  final String name;
  final DateTime created;

  Collection copyWith({String? name}) => Collection(
        id: id,
        name: name ?? this.name,
        created: created,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'created': created.millisecondsSinceEpoch,
      };

  factory Collection.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final name = (json['name'] ?? '').toString().trim();
    final created = json['created'];
    return Collection(
      id: rawId is String && rawId.trim().isNotEmpty ? rawId : newCollectionId(),
      name: name.isEmpty ? 'Untitled' : name,
      created: created is num
          ? DateTime.fromMillisecondsSinceEpoch(created.toInt())
          : DateTime.tryParse(created?.toString() ?? '') ?? DateTime.now(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Collection &&
      other.id == id &&
      other.name == name &&
      other.created == created;

  @override
  int get hashCode => Object.hash(id, name, created);
}

final Random _random = Random();

String newCollectionId() {
  final stamp = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
  final salt = _random.nextInt(1 << 20).toRadixString(36).padLeft(4, '0');
  return 'c$stamp$salt';
}

/// Which notes the list is showing: everything, the notes with no collection,
/// or one collection.
enum CollectionScope { all, unfiled, collection }

@immutable
class CollectionView {
  const CollectionView._(this.scope, this.collectionId);

  const CollectionView.all() : this._(CollectionScope.all, null);
  const CollectionView.unfiled() : this._(CollectionScope.unfiled, null);
  const CollectionView.collection(String id)
      : this._(CollectionScope.collection, id);

  final CollectionScope scope;
  final String? collectionId;

  bool get isAll => scope == CollectionScope.all;

  @override
  bool operator ==(Object other) =>
      other is CollectionView &&
      other.scope == scope &&
      other.collectionId == collectionId;

  @override
  int get hashCode => Object.hash(scope, collectionId);
}
