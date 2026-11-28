import Compression
import Foundation

/// Minimal ZIP support: writes uncompressed entries (readable by Android's ZipInputStream)
/// and reads both stored and deflated entries (Android writes deflated).
enum Zip {
    // MARK: - Writing

    static func archive(_ entries: [(name: String, data: Data)]) -> Data {
        var output = Data()
        var central = Data()
        let (time, date) = dosDateTime(Date())
        var offsets: [Int] = []

        for entry in entries {
            let nameData = Data(entry.name.utf8)
            let crc = crc32(entry.data)
            offsets.append(output.count)

            output.appendUInt32(0x0403_4B50)
            output.appendUInt16(20)
            output.appendUInt16(0)
            output.appendUInt16(0)
            output.appendUInt16(time)
            output.appendUInt16(date)
            output.appendUInt32(crc)
            output.appendUInt32(UInt32(entry.data.count))
            output.appendUInt32(UInt32(entry.data.count))
            output.appendUInt16(UInt16(nameData.count))
            output.appendUInt16(0)
            output.append(nameData)
            output.append(entry.data)

            central.appendUInt32(0x0201_4B50)
            central.appendUInt16(20)
            central.appendUInt16(20)
            central.appendUInt16(0)
            central.appendUInt16(0)
            central.appendUInt16(time)
            central.appendUInt16(date)
            central.appendUInt32(crc)
            central.appendUInt32(UInt32(entry.data.count))
            central.appendUInt32(UInt32(entry.data.count))
            central.appendUInt16(UInt16(nameData.count))
            central.appendUInt16(0)
            central.appendUInt16(0)
            central.appendUInt16(0)
            central.appendUInt16(0)
            central.appendUInt32(0)
            central.appendUInt32(UInt32(offsets.last ?? 0))
            central.append(nameData)
        }

        let centralOffset = output.count
        output.append(central)
        output.appendUInt32(0x0605_4B50)
        output.appendUInt16(0)
        output.appendUInt16(0)
        output.appendUInt16(UInt16(entries.count))
        output.appendUInt16(UInt16(entries.count))
        output.appendUInt32(UInt32(central.count))
        output.appendUInt32(UInt32(centralOffset))
        output.appendUInt16(0)
        return output
    }

    // MARK: - Reading

    static func extract(_ data: Data) -> [String: Data] {
        guard let eocd = endOfCentralDirectory(data) else { return [:] }
        let count = Int(data.uint16(eocd + 10))
        var offset = Int(data.uint32(eocd + 16))
        var result: [String: Data] = [:]

        for _ in 0..<count {
            guard data.uint32(offset) == 0x0201_4B50 else { break }
            let method = data.uint16(offset + 10)
            let compressedSize = Int(data.uint32(offset + 20))
            let uncompressedSize = Int(data.uint32(offset + 24))
            let nameLength = Int(data.uint16(offset + 28))
            let extraLength = Int(data.uint16(offset + 30))
            let commentLength = Int(data.uint16(offset + 32))
            let localOffset = Int(data.uint32(offset + 42))

            let nameStart = offset + 46
            let nameEnd = nameStart + nameLength
            let name = nameEnd <= data.count
                ? (String(data: data.subdata(in: nameStart..<nameEnd), encoding: .utf8) ?? "")
                : ""

            if localOffset + 30 <= data.count {
                let localNameLength = Int(data.uint16(localOffset + 26))
                let localExtraLength = Int(data.uint16(localOffset + 28))
                let dataStart = localOffset + 30 + localNameLength + localExtraLength
                let dataEnd = dataStart + compressedSize
                if dataEnd <= data.count && dataStart <= dataEnd {
                    let payload = data.subdata(in: dataStart..<dataEnd)
                    if method == 0 {
                        result[name] = payload
                    } else if method == 8, let inflated = inflate(payload, size: uncompressedSize) {
                        result[name] = inflated
                    }
                }
            }

            offset += 46 + nameLength + extraLength + commentLength
        }
        return result
    }

    // MARK: - Internals

    private static func endOfCentralDirectory(_ data: Data) -> Int? {
        let minimum = 22
        guard data.count >= minimum else { return nil }
        let lower = max(0, data.count - 65_557)
        var index = data.count - minimum
        while index >= lower {
            if data.uint32(index) == 0x0605_4B50 { return index }
            index -= 1
        }
        return nil
    }

    private static func inflate(_ data: Data, size: Int) -> Data? {
        guard size > 0 else { return Data() }
        var output = Data(count: size)
        let written = output.withUnsafeMutableBytes { destination -> Int in
            guard let destinationBase = destination.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return data.withUnsafeBytes { source -> Int in
                guard let sourceBase = source.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(destinationBase, size, sourceBase, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        return written == size ? output : nil
    }

    private static func dosDateTime(_ date: Date) -> (time: UInt16, date: UInt16) {
        let components = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let year = max(1980, components.year ?? 2024) - 1980
        let month = components.month ?? 1
        let day = components.day ?? 1
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        let second = (components.second ?? 0) / 2
        let dosTime = UInt16((hour << 11) | (minute << 5) | second)
        let dosDate = UInt16((year << 9) | (month << 5) | day)
        return (dosTime, dosDate)
    }

    private static func crc32(_ data: Data) -> UInt32 {
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            let index = Int((crc ^ UInt32(byte)) & 0xFF)
            crc = (crc >> 8) ^ crcTable[index]
        }
        return crc ^ 0xFFFF_FFFF
    }

    private static let crcTable: [UInt32] = (0..<256).map { index -> UInt32 in
        var value = UInt32(index)
        for _ in 0..<8 {
            value = (value & 1) != 0 ? (0xEDB8_8320 ^ (value >> 1)) : (value >> 1)
        }
        return value
    }
}

private extension Data {
    mutating func appendUInt16(_ value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
    }

    mutating func appendUInt32(_ value: UInt32) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8((value >> 16) & 0xFF))
        append(UInt8((value >> 24) & 0xFF))
    }

    func uint16(_ offset: Int) -> UInt16 {
        guard offset >= 0, offset + 2 <= count else { return 0 }
        let low = UInt16(self[startIndex + offset])
        let high = UInt16(self[startIndex + offset + 1])
        return low | (high << 8)
    }

    func uint32(_ offset: Int) -> UInt32 {
        guard offset >= 0, offset + 4 <= count else { return 0 }
        var value: UInt32 = 0
        for index in 0..<4 {
            value |= UInt32(self[startIndex + offset + index]) << (8 * UInt32(index))
        }
        return value
    }
}
