public enum GlyphVocabulary {
    public static let blockClasses: [String] = {
        var list = [""]
        for scalar in UnicodeScalar("A").value...UnicodeScalar("Z").value {
            list.append(String(UnicodeScalar(scalar)!))
        }
        let hiragana = "あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん"
        let katakana = "アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン"
        for ch in hiragana { list.append(String(ch)) }
        for ch in katakana { list.append(String(ch)) }
        return list
    }()
}
