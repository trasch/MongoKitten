import XCTest
import BSON
@testable import MongoCore

/// Read preference support.
///
/// OP_MSG carries the read preference as a `$readPreference` field in the
/// command document; OP_QUERY used the `slaveOk` flag. Without the field a
/// replica-set secondary rejects a read with `NotPrimaryNoSecondaryOk`
/// (code 13435), which is what `slaveOk` alone produced.
final class ReadPreferenceTests: XCTestCase {

    // MARK: - Connection string

    func testPrimaryIsTheDefault() throws {
        XCTAssertEqual(try ConnectionSettings("mongodb://localhost/").readPreference, .primary)

        let settings = ConnectionSettings(
            authentication: .unauthenticated,
            hosts: [.init(hostname: "localhost", port: 27017)])
        XCTAssertEqual(settings.readPreference, .primary)
    }

    func testParsesTheConnectionStringOption() throws {
        let settings = try ConnectionSettings("mongodb://host1,host2/?readPreference=secondaryPreferred")
        XCTAssertEqual(settings.readPreference, .secondaryPreferred)
        XCTAssertEqual(settings.readPreference.rawValue, "secondaryPreferred")
    }

    func testParsesTheOptionCaseInsensitively() throws {
        let settings = try ConnectionSettings("mongodb://localhost/?readPreference=NEAREST")
        XCTAssertEqual(settings.readPreference, .nearest)
    }

    func testUnknownOptionFallsBackToPrimary() throws {
        let settings = try ConnectionSettings("mongodb://localhost/?readPreference=fastest")
        XCTAssertEqual(settings.readPreference, .primary)
    }

    func testAllowsSecondaryReads() {
        XCTAssertTrue(ReadPreference.secondaryPreferred.allowsSecondaryReads)
        XCTAssertTrue(ReadPreference.secondary.allowsSecondaryReads)
        XCTAssertTrue(ReadPreference.primaryPreferred.allowsSecondaryReads)
        XCTAssertTrue(ReadPreference.nearest.allowsSecondaryReads)
        XCTAssertFalse(ReadPreference.primary.allowsSecondaryReads)
    }

    // MARK: - Command documents

    func testReadCommandsCarryThePreference() {
        for command in ["find", "aggregate", "count", "distinct", "listCollections", "listIndexes"] {
            var document = Document()
            document[command] = "collection"
            document.applyReadPreference(.secondaryPreferred)

            let preference = document["$readPreference"] as? Document
            XCTAssertEqual(preference?["mode"] as? String, "secondaryPreferred", "command \(command)")
        }
    }

    func testWritesNeverCarryThePreference() {
        for command in ["insert", "update", "delete", "findAndModify", "createIndexes", "drop", "hello"] {
            var document = Document()
            document[command] = "collection"
            document.applyReadPreference(.secondaryPreferred)

            XCTAssertNil(document["$readPreference"], "command \(command)")
        }
    }

    func testGetMoreIsNotARedirectableRead() {
        var document = Document()
        document.appendValue(Int32(1), forKey: "getMore")
        document.applyReadPreference(.secondaryPreferred)

        XCTAssertNil(document["$readPreference"])
    }

    func testPrimaryAddsNothing() {
        var document = Document()
        document["find"] = "collection"
        document.applyReadPreference(.primary)

        XCTAssertNil(document["$readPreference"])
    }

    @available(*, deprecated, message: "checks the deprecated alias")
    func testSecondaryOkFlagAlias() {
        XCTAssertEqual(OpQueryFlags.slaveOk, OpQueryFlags.secondaryOk)
        XCTAssertTrue(OpQueryFlags(rawValue: 1 << 2).contains(.secondaryOk))
    }

    func testPreferenceDocumentShape() {
        XCTAssertEqual(ReadPreference.secondary.document["mode"] as? String, "secondary")
        XCTAssertEqual(ReadPreference.nearest.document["mode"] as? String, "nearest")
    }
}
