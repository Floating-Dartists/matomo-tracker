/// Generates a 6 character code from [input], always the same for the same
/// [input] while the app is running.
String generateCode(String input) =>
    // 31 bits are at most 6 characters in base 36.
    (input.hashCode & 0x7fffffff)
        .toRadixString(36)
        .toUpperCase()
        .padLeft(6, '0');
