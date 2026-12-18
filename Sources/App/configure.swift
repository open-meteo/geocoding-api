import Logging
import Vapor

func configure(_ app: Application, database: GeocodingDatabase) async throws {
    app.middleware = .init()
    app.middleware.use(
        CORSMiddleware(
            configuration: .init(
                allowedOrigin: .all,
                allowedMethods: [.get, .options],
                allowedHeaders: [.accept, .authorization, .contentType, .origin, .xRequestedWith]
            )
        )
    )
    app.middleware.use(app.makeResponseCompressionMiddleware())
    app.middleware.use(RouteLoggingMiddleware(logLevel: .debug))
    app.middleware.use(ErrorMiddleware.default(environment: app.environment))
    app.middleware.use(ServerErrorLoggingMiddleware())
    try await app.routes.register(collection: GeocodingapiController(database: database))
}

private struct ServerErrorLoggingMiddleware: Middleware {
    func respond(to request: Request, chainingTo next: any Responder) async throws -> Response {
        do {
            return try await next.respond(to: request)
        } catch {
            if ((error as? any AbortError)?.status ?? .internalServerError).kind == .serverError {
                Logger.current.report(error: error, level: .error, metadata: ["path": "\(request.url.path)"])
            }
            throw error
        }
    }
}
