# OpenCombine-OpenCombine

A fork of [OpenCombine/OpenCombine](https://github.com/OpenCombine/OpenCombine) 0.14.0: its API over rule.codes' packages. Not affiliated with OpenCombine.

The original is the work of OpenCombine, under the MIT licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-MIT`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of [OpenCombine](https://github.com/OpenCombine/OpenCombine) 0.14.0, over rule.codes.

Code that is written against OpenCombine builds against this one when its manifest changes the lines below. The modules are still `OpenCombine`, `OpenCombineDispatch`, `OpenCombineFoundation` and `OpenCombineShim`, and OpenCombine's own tests pass against it, but for those named below, which also fail against OpenCombine itself.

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

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. Where another dependency still takes `https://github.com/OpenCombine/OpenCombine`, the root package also sets a mirror, and SwiftPM fetches this fork in its place. SwiftPM reads the address with `.git` at its end as another one, so write the address as the other dependency writes it: set the line that fits, or both:

```sh
swift package config set-mirror --original https://github.com/OpenCombine/OpenCombine --mirror https://github.com/rule-forks/OpenCombine-OpenCombine
swift package config set-mirror --original https://github.com/OpenCombine/OpenCombine.git --mirror https://github.com/rule-forks/OpenCombine-OpenCombine
```

A dependency that names a version of the upstream then takes this fork's `main` as well, because the root package names that branch. A scratch package on Linux with Swift 6.4.4 proved these lines on 23 December 2026: with the mirror it builds, and without it SwiftPM refuses two packages with the same modules.

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

[pointfreeco-combine-schedulers](https://github.com/rule-forks/pointfreeco-combine-schedulers) depends on this one for its trait `OpenCombineSchedulers`.

On macOS 27, seven of OpenCombine's own tests fail against this package, and the same seven fail against OpenCombine 0.14.0 itself. In none of them is the publisher at fault:

- Four in `DispatchQueueSchedulerTests`: the clock of Apple silicon counts in steps of 125/3 nanoseconds, so a time that is no whole number of steps is rounded.
- `testMapKeyPathReflection`: the test looks for the text `KeyPath` in the description of a key path, and Swift now writes `\Int.<computed …>` there. It fails on Linux too.
- `testThrowingFailNonZeroDemand` and `testThrowingFailWithZeroDemand` in `PublisherConcurrencyTests`: they check that a thrown error is freed at once, and Apple's XCTest keeps the last thrown error until the next one.

The copies of these tests in this repository allow for that and check the same behaviour, so `swift test` passes.

On Linux with Swift 6.4, `swift test` builds and runs OpenCombine's tests except one file. `NotificationCenterTests` is left out of the build where Foundation is not Apple's: its test double overrides five methods of `NotificationCenter`, which the open-source Foundation declares in an extension and does not let another module override. OpenCombine 0.14.0 does not build its tests there for the same reason. There, `Fork Tests` checks the publisher against a real `NotificationCenter` instead: demand, cancellation, the lifetime of the center, and equality.

`rule codes fork oracle` runs OpenCombine's tests against this package. It counts a test that fails at OpenCombine 0.14.0 too apart, and fails on every other one.

## What differs from OpenCombine

- added `OpenCombine.ImmediateScheduler`: it conforms to `Sendable` and the `SendableMetatype` that comes with it, which OpenCombine 0.14.0 does not declare. The package builds in Swift 6 mode, where the public `static let shared` needs it. Code written against OpenCombine still builds.

## Notice

The names, documentation and code of OpenCombine are Sergej Jaskiewicz's and OpenCombine's contributors', under the MIT licence in `LICENSE-MIT`.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the MIT licence (`LICENSE-MIT`).
