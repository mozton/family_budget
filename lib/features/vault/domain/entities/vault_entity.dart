class VaultEntity {
  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final String inviteCode;
  final String currency;
  final DateTime? createdAt;

  const VaultEntity({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    required this.inviteCode,
    this.currency = 'DOP',
    this.createdAt,
  });

  bool isOwner(String userId) => ownerId == userId;

  bool isMember(String userId) => memberIds.contains(userId);

  int get memberCount => memberIds.length;

  factory VaultEntity.fromMap(String id, Map<String, dynamic> data) {
    return VaultEntity(
      id: id,
      name: (data['name'] as String?)?.trim().isNotEmpty == true
          ? (data['name'] as String).trim()
          : 'Bóveda familiar',
      ownerId: data['ownerId'] as String? ?? '',
      memberIds: (data['memberIds'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(),
      inviteCode: data['inviteCode'] as String? ?? '',
      currency: data['currency'] as String? ?? 'DOP',
      createdAt: data['createdAt'] is DateTime
          ? data['createdAt'] as DateTime
          : null,
    );
  }
}

class VaultException implements Exception {
  final String message;

  const VaultException(this.message);

  @override
  String toString() => message;
}
