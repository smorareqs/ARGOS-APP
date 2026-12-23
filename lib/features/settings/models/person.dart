/// Una persona de la empresa (`MemberRead`).
class Person {
  const Person({
    required this.id,
    required this.userId,
    required this.fullName,
    required this.email,
    required this.roleKey,
    required this.roleName,
    required this.suspended,
  });

  factory Person.fromJson(Map<String, dynamic> j) => Person(
    id: '${j['id']}',
    userId: '${j['user_id']}',
    fullName: '${j['full_name'] ?? ''}',
    email: '${j['email'] ?? ''}',
    roleKey: '${j['role_key'] ?? ''}',
    roleName: '${j['role_name'] ?? ''}',
    suspended: j['status'] == 'suspended',
  );

  /// Id de la membresía, no del usuario.
  final String id;
  final String userId;
  final String fullName;
  final String email;
  final String roleKey;
  final String roleName;
  final bool suspended;
}

/// Una invitación que todavía no aceptan (`InvitationRead`).
class PendingInvitation {
  const PendingInvitation({required this.id, required this.email, required this.roleName, required this.expired});

  factory PendingInvitation.fromJson(Map<String, dynamic> j) => PendingInvitation(
    id: '${j['id']}',
    email: '${j['email'] ?? ''}',
    roleName: '${j['role_name'] ?? ''}',
    expired: j['status'] == 'expired',
  );

  final String id;
  final String email;
  final String roleName;
  final bool expired;
}
