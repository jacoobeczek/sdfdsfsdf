import Foundation

struct ScanItem: Codable, Identifiable {
    var id = UUID()
    let code: String
    var date = Date()
    var sent = false
}
