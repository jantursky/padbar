import Foundation

/// Both protocol ports exchange protobuf messages prefixed with a varint length.
enum Framing {
    static let maximumLength = 1 << 20

    static func frame(_ payload: Data) -> Data {
        var length = payload.count
        var out = Data()
        while length >= 0x80 {
            out.append(UInt8(length & 0x7F | 0x80))
            length >>= 7
        }
        out.append(UInt8(length))
        out.append(payload)
        return out
    }

    /// Splits a byte stream into messages, however the chunks arrive.
    struct Decoder {
        private var buffer = [UInt8]()

        mutating func append(_ data: Data) throws -> [Data] {
            buffer.append(contentsOf: data)
            var messages: [Data] = []
            var start = 0
            while let (length, header) = try Self.length(of: buffer, from: start) {
                let end = start + header + length
                guard end <= buffer.count else { break }
                messages.append(Data(buffer[(start + header)..<end]))
                start = end
            }
            buffer.removeFirst(start)
            return messages
        }

        private static func length(of bytes: [UInt8], from start: Int) throws -> (Int, Int)? {
            var value = 0
            var shift = 0
            var index = start
            while index < bytes.count {
                value |= Int(bytes[index] & 0x7F) << shift
                if bytes[index] & 0x80 == 0 {
                    guard value <= maximumLength else { throw PadbarError.malformedMessage }
                    return (value, index - start + 1)
                }
                shift += 7
                index += 1
                if shift > 28 { throw PadbarError.malformedMessage }
            }
            return nil
        }
    }
}
