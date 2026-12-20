/// Controls the perceptual distance used to collapse near-duplicate MARD
/// colours. It never changes source pixels; it only chooses a representative
/// among colours already present in the generated grid.
enum ColorMergeStrength {
  light('轻度', 5, 4, 5, 8),
  balanced('中度', 9, 3, 8, 12),
  strong('强度', 13, 2, 12, 18);

  const ColorMergeStrength(
    this.label,
    this.deltaE,
    this.maxColorsPerHue,
    this.backgroundDeltaE,
    this.spatialPenalty,
  );

  final String label;
  final double deltaE;
  final int maxColorsPerHue;
  final double backgroundDeltaE;

  /// Potts disagreement cost in CIE76 ΔE units for the spatial optimizer.
  final double spatialPenalty;
}
