import Testing
@testable import ShowShelf

@Test func nameComesFromTheBundle() { #expect(!AppInfo.name.isEmpty) }
