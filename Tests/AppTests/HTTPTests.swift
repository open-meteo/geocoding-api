import Testing
import Vapor
import VaporTesting

@testable import App

struct HTTPTests {
    @Test
    func responsesAndErrors() async throws {
        let fixture = try DatabaseFixture(count: 20)
        defer { fixture.remove() }
        let database = try fixture.build()
        let id = try #require(fixture.places.first?.id)
        try await withApp { app in
            try await configure(app, database: database)
            app.routes.get("failure") { _ -> Response in throw GeocodingApiError.databaseInvariant }
            let options = LiveTestOptions(clientOptions: .init(configuration: .init(decompression: .disabled)))
            try await app.testing(.running, options: options) { client in
                var compressed = try await client.get("/v1/search?name=Spring", headers: [.acceptEncoding: "gzip"])
                #expect(compressed.status == .ok)
                #expect(compressed.headers[.contentEncoding] == "gzip")
                #expect(compressed.headers[.vary]?.contains("Accept-Encoding") == true)
                let gzip = try #require(await compressed.body.collect())
                #expect(gzip.starts(with: [0x1f, 0x8b]))

                var json = try await client.get("/v1/get?id=\(id)", headers: [.origin: "https://example.com"])
                #expect(json.status == .ok)
                #expect(json.headers[.contentEncoding] == nil)
                #expect(json.headers[.accessControlAllowOrigin] == "*")
                #expect(json.headers.contentType == .json)
                let jsonData = try #require(await json.body.collect())
                let decodedJSON = try GeocodingApi.Geoname(jsonUTF8Data: jsonData)
                #expect(decodedJSON.id == id)

                var protobuf = try await client.get("/v1/get?id=\(id)&format=protobuf")
                #expect(protobuf.status == .ok)
                #expect(protobuf.headers.contentType == .init(type: "application", subType: "x-protobuf"))
                let protobufData = try #require(await protobuf.body.collect())
                let decodedProtobuf = try GeocodingApi.Geoname(serializedBytes: protobufData)
                #expect(decodedProtobuf == decodedJSON)

                let error = try await client.get("/v1/get?id=invalid", headers: [.origin: "https://example.com"])
                #expect(error.status == .badRequest)
                #expect(error.headers[.accessControlAllowOrigin] == "*")

                let failure = try await client.get("/failure")
                #expect(failure.status == .internalServerError)

                let preflight = try await client.send(
                    .init(
                        method: .options,
                        url: "/v1/search",
                        headers: [.origin: "https://example.com", .accessControlRequestMethod: "GET"]
                    )
                )
                #expect(preflight.status == .ok)
                #expect(preflight.headers[.accessControlAllowOrigin] == "*")
            }
        }
    }
}
