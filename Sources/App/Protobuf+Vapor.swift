import Foundation
import HTTPTypes
import SwiftProtobuf
import Vapor

extension HTTPField.Name {
    static let encodingTime = Self("X-Encoding-Time")!
}

enum ProtobufSerializationFormat: String, Codable {
    case json
    case protobuf
}

extension Message {
    /// Encode a protobuf message to a vapor response given a format
    func encode(format: ProtobufSerializationFormat?) throws -> Response {
        let start = ContinuousClock.now
        var response = Response()
        switch format ?? .json {
        case .json:
            var o = JSONEncodingOptions()
            o.preserveProtoFieldNames = true
            response.body = Response.Body(data: try self.jsonUTF8Data(options: o))
            response.headers.contentType = .json
        case .protobuf:
            response.body = Response.Body(data: try self.serializedData())
            response.headers.contentType = .init(type: "application", subType: "x-protobuf")
        }
        response.headers[.encodingTime] = "\(start.duration(to: .now) / .milliseconds(1)) ms"
        response.headers.cacheControl = .init(isPublic: true, maxAge: 86_400)
        return response
    }
}
