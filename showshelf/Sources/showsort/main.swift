import Foundation

exit(CLI.run(Array(CommandLine.arguments.dropFirst())) { print($0) })
