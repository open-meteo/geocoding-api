import ArgumentParser
import Configuration
import Foundation
import Logging
import Vapor

@main
struct GeocodingCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "geocoding-api",
        abstract: "Serve and manage the geocoding database.",
        subcommands: [ServeCommand.self, BuildDatabaseCommand.self, VerifyDatabaseCommand.self],
        defaultSubcommand: ServeCommand.self
    )

    static func main() async {
        let level = ProcessInfo.processInfo.environment["LOG_LEVEL"].flatMap(Logger.Level.init(rawValue:)) ?? .info
        LoggingSystem.bootstrap { label in
            var handler = StreamLogHandler.standardOutput(label: label)
            handler.logLevel = level
            return handler
        }
        await main(nil)
    }
}

struct ServeCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(commandName: "serve", abstract: "Start the HTTP server.")

    func makeApplication(provider: EnvironmentVariablesProvider = .init()) throws -> Application {
        let config = ConfigReader(provider: provider)
        let api = config.scoped(to: "api")
        guard api.string(forKey: "bind") == nil, api.string(forKey: "unix-socket") == nil else {
            throw ValidationError("Replace API_BIND or API_UNIX_SOCKET with API_HOSTNAME and API_PORT.")
        }
        if api.string(forKey: "hostname") == "" {
            throw ValidationError("API_HOSTNAME must not be empty.")
        }
        if api.string(forKey: "port") != nil {
            guard let port = api.int(forKey: "port"), (1...65535).contains(port) else {
                throw ValidationError("API_PORT must be an integer between 1 and 65535.")
            }
        }
        return try Application(Environment.detect(from: config), configReader: api)
    }

    func run() async throws {
        let app = try makeApplication()
        try await configure(app, database: GeocodingDatabase.open(logger: Logger.current))
        try await app.start()
    }
}
