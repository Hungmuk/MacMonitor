import Foundation

@main
enum ModelTests {
    static func main() throws {
        var prefs = Preferences()
        precondition(prefs.rows == [[.cpu, .gpu], [.memory], [.network]])
        precondition(prefs.interval == 1 && prefs.width == 340 && !prefs.locked)
        let normalHeight = prefs.height
        prefs.width = 250
        precondition(prefs.compact && prefs.height < normalHeight)
        prefs.enabled = Set(Metric.allCases)
        prefs.order = [.gpu, .memory, .cpu, .temperature, .disk, .power, .network, .fan]
        precondition(prefs.rows.count == 8)
        for metric in Metric.allCases {
            for mode in metric.modes {
                prefs.modes[metric] = mode
                precondition(prefs.height.isFinite && prefs.height > 0)
            }
        }
        let data = try JSONEncoder().encode(prefs)
        let restored = try JSONDecoder().decode(Preferences.self, from: data)
        precondition(restored.rows == prefs.rows && restored.modes == prefs.modes)
        let sample = Frame(values: ["rx":12800000, "tx":1200, "memory":58.2, "pressure":1])
        precondition(sample.bytes("rx") == "12.8 MB/s")
        precondition(sample.bytes("tx", rate:false) == "1.2 KB")
        precondition(sample.bytes("absent") == "—")
        precondition(sample.fmt("memory","%") == "58%")
        precondition(sample.pressure == "正常")
        print("PASS · layout, preferences and measurement formatting")
    }
}
