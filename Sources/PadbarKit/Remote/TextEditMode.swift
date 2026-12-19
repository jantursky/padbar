/// How `RemoteClient.sendText` changes the focused field.
public enum TextEditMode: Sendable {
    /// Insert at the cursor. The default, and what version 1.0 always did.
    case insert
    /// Replace the whole content of the field. Falls back to `insert` until the TV reports the field's value.
    case replace
}
