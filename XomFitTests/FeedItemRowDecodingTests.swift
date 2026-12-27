import XCTest
@testable import Xomfit

final class FeedItemRowDecodingTests: XCTestCase {
    private func row(payload: String) throws -> FeedItemRow {
        let json = """
        {"id":"f1","user_id":"u1","activity_type":"workout","caption":null,
         "payload":\(payload),"visibility":"friends","created_at":"2026-12-01T10:00:00Z"}
        """
        return try JSONDecoder().decode(FeedItemRow.self, from: Data(json.utf8))
    }

    private func object(_ text: String) throws -> NSDictionary {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? NSDictionary)
    }

    func testStringPayloadIsKeptAsIs() throws {
        let decoded = try row(payload: #""{\"workoutId\":\"W1\",\"rating\":3}""#)
        XCTAssertEqual(decoded.payload, #"{"workoutId":"W1","rating":3}"#)
    }

    func testObjectPayloadReadsTheSameAsItsStringForm() throws {
        let fromObject = try row(payload: #"{"workoutId":"W1","rating":3,"photoURLs":["a"]}"#)
        let fromString = try row(payload: #""{\"workoutId\":\"W1\",\"rating\":3,\"photoURLs\":[\"a\"]}""#)
        XCTAssertEqual(try object(fromObject.payload), try object(fromString.payload))
    }
}
