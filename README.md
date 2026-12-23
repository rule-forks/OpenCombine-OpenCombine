# OpenCombine-OpenCombine

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `OpenCombine/OpenCombine`. Not affiliated with `OpenCombine`.

The API of [OpenCombine](https://github.com/OpenCombine/OpenCombine) 0.14.0, over rule.codes.

Code that is written against OpenCombine builds against this one when its manifest changes the lines below. The modules are still `OpenCombine`, `OpenCombineDispatch`, `OpenCombineFoundation` and `OpenCombineShim`, and OpenCombine's own tests pass against it, but for the one under [What differs from OpenCombine](#what-differs-from-opencombine).

| OpenCombine's name | What gives it here |
|---|---|
| `Publisher`, `Subscriber`, `Subscription`, `Scheduler`, the subjects and every operator in `Publishers` | OpenCombine's code: rule.codes has no package that implements Combine's publishers |
| `DispatchQueue.OCombine`, `RunLoop.OCombine`, `OperationQueue.OCombine` and the Foundation publishers | OpenCombine's code, over Dispatch and Foundation |
| `OpenCombineShim` | OpenCombine's code: Apple's Combine where it can be imported, OpenCombine elsewhere |

```swift
// OpenCombine's package
.package(url: "https://github.com/OpenCombine/OpenCombine", from: "0.14.0")
.product(name: "OpenCombineShim", package: "opencombine")

// This fork
.package(url: "https://github.com/rule-forks/OpenCombine-OpenCombine", branch: "main")
.product(name: "OpenCombineShim", package: "OpenCombine-OpenCombine")
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. Where another dependency still takes `https://github.com/OpenCombine/OpenCombine`, the root package also sets a mirror, and SwiftPM fetches this fork in its place:

```sh
swift package config set-mirror --original https://github.com/OpenCombine/OpenCombine --mirror https://github.com/rule-forks/OpenCombine-OpenCombine
```

A dependency that names a version of the upstream then takes this fork's `main` as well, because the root package names that branch. A scratch package on Linux with Swift 6.4.2 proved these lines on 14 December 2026: with the mirror it builds, and without it SwiftPM refuses two packages with the same modules.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

[pointfreeco-combine-schedulers](https://github.com/rule-forks/pointfreeco-combine-schedulers) depends on this one for its trait `OpenCombineSchedulers`.

On macOS 27, seven of OpenCombine's tests fail against this package and against OpenCombine 0.14.0 itself: four in `DispatchQueueSchedulerTests`, `testMapKeyPathReflection`, and two in `PublisherConcurrencyTests`.

On Linux with Swift 6.4, `swift test` builds and runs OpenCombine's tests except one file. `NotificationCenterTests` is left out of the build where Foundation is not Apple's: its test double overrides five methods of `NotificationCenter`, which the open-source Foundation declares in an extension and does not let another module override. OpenCombine 0.14.0 does not build its tests there for the same reason. There, `Fork Tests` checks the publisher against a real `NotificationCenter` instead: demand, cancellation, the lifetime of the center, and equality.

`rule codes fork oracle` runs OpenCombine's tests against this package. It names the test below as a known failure and fails on every other one.

## What differs from OpenCombine

- test `OpenCombineTests.MapKeyPathTests.testMapKeyPathReflection`: accepted. The test looks for the text `KeyPath` in the description of a key path, and Swift now describes a key path as `\Int.<computed …>`, so that text is gone. It fails at OpenCombine 0.14.0 itself too. The mirror holds the key path itself, as OpenCombine's does; only the text of Swift's description changed. The copy of the test in this repository expects `\Int.` instead, so `swift test` passes; `rule codes fork oracle` runs OpenCombine's copy, which still fails.

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, documentation and code of OpenCombine are Sergej Jaskiewicz's and OpenCombine's contributors', under the MIT licence in `LICENSE-MIT`.
