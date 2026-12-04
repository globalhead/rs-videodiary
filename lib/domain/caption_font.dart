/* *****************************************
 *
 * The ten fonts a movie's dates and captions can use. [family] matches the
 * font family in pubspec.yaml; keep both lists in step.
 *
 */
enum CaptionFont {
  sora('Sora', 'Sora', 800),
  inter('Inter', 'Inter', null),
  playfairDisplay('PlayfairDisplay', 'Playfair Display', null),
  lora('Lora', 'Lora', null),
  bebasNeue('BebasNeue', 'Bebas Neue', null),
  archivoBlack('ArchivoBlack', 'Archivo Black', null),
  spaceMono('SpaceMono', 'Space Mono', null),
  caveat('Caveat', 'Caveat', null),
  permanentMarker('PermanentMarker', 'Permanent Marker', null),
  pacifico('Pacifico', 'Pacifico', null);

  ///
  /// Creates the entry.
  ///
  const CaptionFont(this.family, this.displayName, this.weight);

  /// The family name Flutter knows the font by.
  final String family;

  /// The font's own name, shown in the font list. Never translated.
  final String displayName;

  /// The weight to ask for when the family has several, such as Sora.
  final int? weight;
}
