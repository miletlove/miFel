import Foundation

struct TestFailure: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

func expect(_ condition: @autoclosure () -> Bool, _ message: String = "", file: String = #fileID, line: Int = #line) throws {
    if !condition() {
        throw TestFailure(message: "Assertion failed at \(file):\(line) \(message)")
    }
}

func expectEqual<T: Equatable>(_ actual: T, _ expected: T, _ message: String = "", file: String = #fileID, line: Int = #line) throws {
    if actual != expected {
        throw TestFailure(message: "Expected \(expected), got \(actual) at \(file):\(line) \(message)")
    }
}

@main
struct MiFelTestRunner {
    static func main() {
        var tests: [(String, () throws -> Void)] = []
        tests.append(contentsOf: DomainTests.allTests)
        tests.append(contentsOf: VaultStoreTests.allTests)

        var passed = 0
        var failed = 0
        for (name, body) in tests {
            do {
                try body()
                print("  PASS  \(name)")
                passed += 1
            } catch {
                print("  FAIL  \(name): \(error)")
                failed += 1
            }
        }
        print("\nExecuted \(passed + failed) tests: \(passed) passed, \(failed) failed.")
        exit(failed == 0 ? 0 : 1)
    }
}
