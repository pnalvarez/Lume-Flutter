/// Remembers whether the pre-permission dialog was already answered.
abstract interface class IPushPromptRepository {
  Future<bool> hasSeenPushPrompt();

  Future<void> markPushPromptSeen();
}
