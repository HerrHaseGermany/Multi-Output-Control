/// Tracks successfully handled down/up pairs without applying a second change on release.
struct MediaKeySequence {
    private var consumed: Set<Int> = []
    mutating func reset() { consumed.removeAll() }
    mutating func handle(key: Int, state: Int, repeated: Bool, perform: (Int) -> Bool) -> Bool {
        guard [0, 1, 7].contains(key) else { return false }
        if state == 0x0b { return consumed.remove(key) != nil }
        guard state == 0x0a else { return false }
        if key == 7 && repeated && consumed.contains(key) { return true }
        guard perform(key) else {
            consumed.remove(key)
            return false
        }
        consumed.insert(key)
        return true
    }
}
