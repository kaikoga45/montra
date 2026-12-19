import Foundation

/// RFC 4180 compliant CSV reader: supports quoted fields, escaped quotes (`""`), embedded commas
/// and newlines inside quoted fields, and CRLF / LF / CR record separators.
/// Parsing works on Unicode scalars so a CRLF pair is never folded into one grapheme cluster.
enum CSVParser {

    /// Splits CSV text into raw records of fields. A trailing newline does not produce an extra
    /// empty record; blank lines are returned as single empty fields and filtered by the planner.
    static func parse(_ text: String) -> [[String]] {
        var records: [[String]] = []
        var fields: [String] = []
        var field = ""
        var inQuotes = false

        let scalars = Array(text.unicodeScalars)
        let quote: Unicode.Scalar = "\""
        let comma: Unicode.Scalar = ","
        let carriageReturn: Unicode.Scalar = "\r"
        let lineFeed: Unicode.Scalar = "\n"

        var index = 0

        func finishRecord() {
            fields.append(field)
            field = ""
            records.append(fields)
            fields = []
        }

        while index < scalars.count {
            let scalar = scalars[index]

            if inQuotes {
                if scalar == quote {
                    let next = index + 1
                    if next < scalars.count && scalars[next] == quote {
                        field.unicodeScalars.append(quote)
                        index = next + 1
                    } else {
                        inQuotes = false
                        index = next
                    }
                } else {
                    field.unicodeScalars.append(scalar)
                    index += 1
                }
                continue
            }

            if scalar == quote {
                if field.isEmpty {
                    inQuotes = true
                } else {
                    field.unicodeScalars.append(scalar)
                }
                index += 1
            } else if scalar == comma {
                fields.append(field)
                field = ""
                index += 1
            } else if scalar == carriageReturn {
                finishRecord()
                if index + 1 < scalars.count && scalars[index + 1] == lineFeed {
                    index += 2
                } else {
                    index += 1
                }
            } else if scalar == lineFeed {
                finishRecord()
                index += 1
            } else {
                field.unicodeScalars.append(scalar)
                index += 1
            }
        }

        // Flush the final record when the input does not end with a line break and has content.
        if !field.isEmpty || !fields.isEmpty {
            finishRecord()
        }

        return records
    }
}
