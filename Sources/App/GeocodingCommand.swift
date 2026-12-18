import ArgumentParser
import Configuration
import Foundation
import Logging
import Vapor

public struct GeocodingCommand: AsyncParsableCommand {
    public static let configuration = CommandConfiguration(
        commandName: "geocoding-api",
        abstract: "Serve and manage the geocoding database.",
        subcommands: [ServeCommand.self, BuildDatabaseCommand.self, VerifyDatabaseCommand.self],
        defaultSubcommand: ServeCommand.self
    )

    public init() {}
}

struct ServeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(commandName: "serve", abstract: "Start the HTTP server.")

    @Option(name: [.customLong("env"), .customShort("e")], help: "Environment (defaults to VAPOR_ENV or development).")
    var environment: String?

    @Option(name: [.long, .customShort("H")])
    var hostname: String?
    @Option(name: .shortAndLong)
    var port: Int?
    @Option(name: [.long, .customShort("b")], help: "Bind to hostname:port.")
    var bind: String?
    @Option
    var unixSocket: String?

    func makeApplication() throws -> Application {
        let environment = Environment(
            configString: environment ?? ProcessInfo.processInfo.environment["VAPOR_ENV"] ?? "development"
        )!
        // Keep the shell's HOSTNAME from overriding the CLI address at startup.
        let app = try Application(environment, configReader: .init(provider: InMemoryProvider(values: [:])))
        switch (bind, unixSocket, hostname, port) {
        case (let address?, nil, nil, nil):
            let parts = address.split(separator: ":", omittingEmptySubsequences: false)
            guard parts.count == 2, !parts[0].isEmpty, let port = Int(parts[1]) else {
                throw ValidationError("Expected --bind hostname:port.")
            }
            app.serverConfiguration.address = .hostname(String(parts[0]), port: port)
        case (nil, let path?, nil, nil):
            app.serverConfiguration.address = .unixDomainSocket(path: path)
        case (nil, nil, _, _):
            if let hostname { app.serverConfiguration.hostname = hostname }
            if let port { app.serverConfiguration.port = port }
        default:
            throw ValidationError("Use --bind, --unix-socket, or --hostname/--port.")
        }
        if let port = app.serverConfiguration.port, !(1...65535).contains(port) {
            throw ValidationError("Port must be between 1 and 65535.")
        }
        return app
    }

    func run() async throws {
        let app = try makeApplication()
        TimeZone.ReferenceType.default = TimeZone(abbreviation: "GMT")!
        try await configure(app, database: GeocodingDatabase.open(logger: Logger.current))
        try await app.start()
    }
}
