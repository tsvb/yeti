// Asks whether this Mac can run Apple's on-device language model. Temporary; see the workflow step that runs it.
import Foundation
#if canImport(FoundationModels)
import FoundationModels
if #available(macOS 26, *) {
    print("ON-DEVICE MODEL:", SystemLanguageModel.default.availability)
} else { print("ON-DEVICE MODEL: needs macOS 26") }
#else
print("ON-DEVICE MODEL: this SDK has none")
#endif
