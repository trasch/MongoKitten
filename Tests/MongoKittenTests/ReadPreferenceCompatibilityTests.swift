import XCTest
import MongoCore
import MongoKitten

/// The pre-rename API keeps working.
///
/// MongoDB renamed the `slaveOk` flag to `secondaryOk`; the old spelling
/// remains as a deprecated alias so existing callers keep compiling.
final class ReadPreferenceCompatibilityTests: XCTestCase {

    @available(*, deprecated, message: "checks the deprecated alias")
    func testSlaveOkRemainsAnAliasForSecondaryOk() async throws {
        let cluster = try MongoCluster(
            lazyConnectingTo: try ConnectionSettings("mongodb://localhost:27017"))

        XCTAssertFalse(cluster.secondaryOk)
        XCTAssertEqual(cluster.readPreference, .primary)

        cluster.slaveOk = true
        XCTAssertTrue(cluster.secondaryOk)
        XCTAssertEqual(cluster.readPreference, .secondaryPreferred)

        cluster.slaveOk = false
        XCTAssertFalse(cluster.secondaryOk)
        XCTAssertEqual(cluster.readPreference, .primary)

        cluster.secondaryOk = true
        XCTAssertEqual(cluster.readPreference, .secondaryPreferred)

        await cluster.disconnect()
    }

    func testReadPreferenceDrivesSecondaryOk() async throws {
        let cluster = try MongoCluster(
            lazyConnectingTo: try ConnectionSettings("mongodb://localhost:27017"))

        cluster.readPreference = .secondary
        XCTAssertTrue(cluster.secondaryOk)

        cluster.readPreference = .primary
        XCTAssertFalse(cluster.secondaryOk)

        await cluster.disconnect()
    }
}
