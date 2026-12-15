// ACCOUNT PROFILE
class AccountProfile {
  final String name;
  final String email;

  const AccountProfile({
    this.name = '',
    this.email = '',
  });

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'email': email,
    };
  }

  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    return AccountProfile(
      name: json['name'] as String? ?? '',
      email: json['email'] as String? ?? '',
    );
  }
}
