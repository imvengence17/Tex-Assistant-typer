/// Visual and behavioral states of the VoxPilot floating character companion.
enum CharacterState {
  idle('Idle'),
  listening('Listening'),
  processing('Processing'),
  thinking('Thinking'),
  answering('Answering'),
  error('Error'),
  offline('Offline');

  const CharacterState(this.label);
  final String label;

  /// Expected filename stem inside `assets/character/`.
  String get assetStem => name;
}
