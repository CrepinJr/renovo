import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/kit_penitent_step.dart';

class KitPenitentRepository {
  KitPenitentRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Future<List<KitPenitentStep>> loadSteps() async {
    final content = await _bundle.loadString('assets/data/kit_penitent.json');
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, dynamic> || decoded['steps'] is! List) {
      throw const FormatException(
        'Le fichier du Kit du pénitent doit contenir une liste "steps".',
      );
    }
    return (decoded['steps']! as List<dynamic>)
        .map((step) {
          if (step is! Map<String, dynamic>) {
            throw const FormatException('Étape invalide dans le Kit.');
          }
          return KitPenitentStep.fromJson(step);
        })
        .toList(growable: false);
  }
}
