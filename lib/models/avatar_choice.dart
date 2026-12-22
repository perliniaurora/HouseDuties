class AvatarChoice {
  final String colorKey;
  final String iconKey;

  const AvatarChoice({this.colorKey = 'sage', this.iconKey = 'initials'});

  static const colorKeys = {'sage', 'terracotta', 'ochre', 'slate', 'plum'};
  static const iconKeys = {
    'initials',
    'leaf',
    'coffee',
    'home',
    'sparkles',
    'pet',
    'star',
    'sun',
  };

  static AvatarChoice parse(String? code) {
    final parts = code?.split(':');
    if (parts == null || parts.length != 3 || parts.first != 'avatar') {
      return const AvatarChoice();
    }
    return AvatarChoice(
      colorKey: colorKeys.contains(parts[1]) ? parts[1] : 'sage',
      iconKey: iconKeys.contains(parts[2]) ? parts[2] : 'initials',
    );
  }

  String get code => 'avatar:$colorKey:$iconKey';

  static String initials(String name) {
    final words = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty);
    return words
        .take(2)
        .map((word) => String.fromCharCode(word.runes.first).toUpperCase())
        .join();
  }
}
