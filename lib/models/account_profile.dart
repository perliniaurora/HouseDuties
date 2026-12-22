// ACCOUNT PROFILE
class AccountProfile {
  final String name;
  final String email;

  final String avatarCode;

  const AccountProfile({this.name = '', this.email = '', this.avatarCode = ''});

  Map<String, dynamic> toJson() {
    return {'name': name, 'email': email, 'avatarCode': avatarCode};
  }

  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    return AccountProfile(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
      avatarCode: json['avatarCode'] as String? ?? '',
    );
  }
}
