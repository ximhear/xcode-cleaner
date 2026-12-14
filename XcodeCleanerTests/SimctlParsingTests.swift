import Foundation
import Testing
@testable import XcodeCleaner

struct SimctlParsingTests {
    static let devicesJSON = Data("""
    {
      "devices" : {
        "com.apple.CoreSimulator.SimRuntime.iOS-27-2" : [
          {
            "lastBootedAt" : "2026-12-10T08:00:00Z",
            "dataPath" : "/x/data",
            "dataPathSize" : 1200000,
            "logPath" : "/x/log",
            "udid" : "AAAA-1111",
            "isAvailable" : true,
            "deviceTypeIdentifier" : "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro",
            "state" : "Booted",
            "name" : "iPhone 17 Pro"
          },
          {
            "udid" : "BBBB-2222",
            "isAvailable" : true,
            "state" : "Shutdown",
            "name" : "iPad Air"
          }
        ],
        "com.apple.CoreSimulator.SimRuntime.iOS-17-5" : [
          {
            "udid" : "CCCC-3333",
            "isAvailable" : false,
            "availabilityError" : "runtime profile not found",
            "state" : "Shutdown",
            "name" : "iPhone 15"
          }
        ]
      }
    }
    """.utf8)

    static let runtimesJSON = Data("""
    {
      "11111111-AAAA" : {
        "build" : "23C55",
        "deletable" : true,
        "identifier" : "11111111-AAAA",
        "kind" : "Disk Image",
        "lastUsedAt" : "2026-12-10T08:00:00.123Z",
        "platformIdentifier" : "com.apple.platform.iphonesimulator",
        "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.iOS-27-2",
        "sizeBytes" : 9000000000,
        "state" : "Ready",
        "version" : "27.2"
      },
      "22222222-BBBB" : {
        "build" : "22E238",
        "deletable" : true,
        "identifier" : "22222222-BBBB",
        "platformIdentifier" : "com.apple.platform.iphonesimulator",
        "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.iOS-18-4",
        "sizeBytes" : 8000000000,
        "version" : "18.4"
      },
      "33333333-CCCC" : {
        "deletable" : false,
        "identifier" : "33333333-CCCC",
        "platformIdentifier" : "com.apple.platform.watchsimulator",
        "runtimeIdentifier" : "com.apple.CoreSimulator.SimRuntime.watchOS-11-0",
        "sizeBytes" : 4000000000,
        "version" : "11.0"
      }
    }
    """.utf8)

    @Test func runtimeDisplayName() {
        #expect(SimctlParsing.runtimeDisplayName("com.apple.CoreSimulator.SimRuntime.iOS-27-2") == "iOS 27.2")
        #expect(SimctlParsing.runtimeDisplayName("com.apple.CoreSimulator.SimRuntime.xrOS-3-0") == "xrOS 3.0")
        #expect(SimctlParsing.runtimeDisplayName("weird") == "weird")
        #expect(SimctlParsing.runtimeDisplayName("com.apple.CoreSimulator.SimRuntime.iOS-27-2-iPhone19-4")
            == "iOS 27.2 (iPhone19-4)")
    }

    @Test func splitsDevicesByAvailability() throws {
        let list = try SimctlParsing.decodeDevices(Self.devicesJSON)
        let items = SimctlParsing.deviceItems(list) { device in
            DirectorySize(bytes: device.dataPathSize ?? 500, latestModification: nil)
        }

        #expect(items.available.count == 2)
        #expect(items.unavailable.count == 1)
        #expect(items.unavailable[0].detail == "runtime profile not found")
        #expect(items.unavailable[0].category == .unavailableSimulators)

        let booted = try #require(items.available.first { $0.name == "iPhone 17 Pro" })
        #expect(!booted.isSelectable)
        #expect(booted.detail == "iOS 27.2")
        #expect(booted.lastModified != nil)
        #expect(booted.removal == .simulatorDevice(udid: "AAAA-1111"))
    }

    @Test func parsesRuntimes() throws {
        let items = SimctlParsing.runtimeItems(try SimctlParsing.decodeRuntimes(Self.runtimesJSON))

        #expect(items.count == 3)
        let ios27 = try #require(items.first { $0.version == "27.2" })
        #expect(ios27.name == "iOS 27.2")
        #expect(ios27.groupKey == "iOS")
        #expect(ios27.sizeBytes == 9_000_000_000)
        #expect(ios27.lastModified != nil)

        let watch = try #require(items.first { $0.groupKey == "watchOS" })
        #expect(!watch.isSelectable)
    }

    @Test func recommendsOnlyOlderRuntimes() throws {
        let items = SimctlParsing.runtimeItems(try SimctlParsing.decodeRuntimes(Self.runtimesJSON))
        let result = CategoryScanResult(category: .simulatorRuntimes, items: items)

        let ids = DefaultSelectionPolicy.recommendedIDs(for: result)

        #expect(ids == [CleanupItem.makeID(.simulatorRuntimes, "22222222-BBBB")])
    }
}
