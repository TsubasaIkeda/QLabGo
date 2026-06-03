import Foundation

/// 最小構成の OSC 1.0 メッセージエンコーダ。
/// GO 用途に必要な int32 / float32 / string 引数のみ対応。外部ライブラリ非依存。
/// ※ iOS ターゲットにのみ追加する（送信は iPhone が担当）。
struct OSCMessage {

    let address: String
    let arguments: [OSCArgument]

    init(_ address: String, _ arguments: [OSCArgument] = []) {
        self.address = address
        self.arguments = arguments
    }

    /// OSC バイナリ（UDP データグラム本体）へエンコードする。
    func encoded() -> Data {
        var data = OSCMessage.oscString(address)

        var typeTag = ","
        for argument in arguments {
            typeTag.append(argument.typeTagCharacter)
        }
        data.append(OSCMessage.oscString(typeTag))

        for argument in arguments {
            data.append(argument.encoded())
        }
        return data
    }

    /// OSC 文字列: NUL 終端し、4 バイト境界までゼロパディング。
    static func oscString(_ string: String) -> Data {
        var data = Data(string.utf8)
        data.append(0)
        while data.count % 4 != 0 {
            data.append(0)
        }
        return data
    }
}

enum OSCArgument {
    case int32(Int32)
    case float32(Float)
    case string(String)

    var typeTagCharacter: Character {
        switch self {
        case .int32:   return "i"
        case .float32: return "f"
        case .string:  return "s"
        }
    }

    func encoded() -> Data {
        switch self {
        case .int32(let value):
            var bigEndian = value.bigEndian
            return withUnsafeBytes(of: &bigEndian) { Data($0) }
        case .float32(let value):
            var bigEndian = value.bitPattern.bigEndian
            return withUnsafeBytes(of: &bigEndian) { Data($0) }
        case .string(let value):
            return OSCMessage.oscString(value)
        }
    }
}
