class KitPenitentGroup {
  const KitPenitentGroup({required this.title, required this.items});

  final String title;
  final List<String> items;

  factory KitPenitentGroup.fromJson(Map<String, dynamic> json) {
    return KitPenitentGroup(
      title: _requiredString(json, 'title'),
      items: _stringList(json, 'items'),
    );
  }
}

class KitPenitentStep {
  const KitPenitentStep({
    required this.title,
    required this.shortTitle,
    required this.illustration,
    this.groups = const [],
    this.intro,
    this.numberedItems = const [],
    this.bulletItems = const [],
    this.callout,
  });

  final String title;
  final String shortTitle;
  final String illustration;
  final List<KitPenitentGroup> groups;
  final String? intro;
  final List<String> numberedItems;
  final List<String> bulletItems;
  final String? callout;

  factory KitPenitentStep.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['groups'];
    if (rawGroups != null && rawGroups is! List) {
      throw const FormatException('Le champ "groups" doit être une liste.');
    }
    return KitPenitentStep(
      title: _requiredString(json, 'title'),
      shortTitle: _requiredString(json, 'shortTitle'),
      illustration: _requiredString(json, 'illustration'),
      groups: (rawGroups as List<dynamic>? ?? const [])
          .map((group) {
            if (group is! Map<String, dynamic>) {
              throw const FormatException('Groupe invalide dans le Kit.');
            }
            return KitPenitentGroup.fromJson(group);
          })
          .toList(growable: false),
      intro: _optionalString(json, 'intro'),
      numberedItems: _stringList(json, 'numberedItems'),
      bulletItems: _stringList(json, 'bulletItems'),
      callout: _optionalString(json, 'callout'),
    );
  }
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Le champ "$key" doit être une chaîne non vide.');
  }
  return value;
}

String? _optionalString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Le champ "$key" doit être une chaîne.');
  }
  return value;
}

List<String> _stringList(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value == null) return const [];
  if (value is! List || value.any((item) => item is! String)) {
    throw FormatException('Le champ "$key" doit être une liste de chaînes.');
  }
  return value.cast<String>().toList(growable: false);
}
