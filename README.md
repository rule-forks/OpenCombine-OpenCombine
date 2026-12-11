# OpenCombine-OpenCombine

The API of [OpenCombine](https://github.com/OpenCombine/OpenCombine) 0.14.0, over rule.codes. This package is under AGPL 3.0 only (`LICENSE.md`); a commercial licence is sold at https://rule.codes.

Code that is written against OpenCombine builds against this one by changing the package it names. The modules are still `OpenCombine`, `OpenCombineDispatch`, `OpenCombineFoundation` and `OpenCombineShim`, and OpenCombine's own tests pass against it.

| OpenCombine's name | What gives it here |
|---|---|
| `Publisher`, `Subscriber`, `Subscription`, `Scheduler`, the subjects and every operator in `Publishers` | OpenCombine's code: rule.codes has no package that implements Combine's publishers |
| `DispatchQueue.OCombine`, `RunLoop.OCombine`, `OperationQueue.OCombine` and the Foundation publishers | OpenCombine's code, over Dispatch and Foundation |
| `OpenCombineShim` | OpenCombine's code: Apple's Combine where it can be imported, OpenCombine elsewhere |

```swift
.package(url: "https://github.com/rule-forks/OpenCombine-OpenCombine", branch: "main")

.product(name: "OpenCombineShim", package: "OpenCombine-OpenCombine")
```

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

[pointfreeco-combine-schedulers](https://github.com/rule-forks/pointfreeco-combine-schedulers) depends on this one for its trait `OpenCombineSchedulers`.

On macOS 27, seven of OpenCombine's tests fail against this package and against OpenCombine 0.14.0 itself: four in `DispatchQueueSchedulerTests`, `testMapKeyPathReflection`, and two in `PublisherConcurrencyTests`. On Linux with Swift 6.4, OpenCombine's test target does not build, here or upstream: `NotificationCenterTests` overrides methods that Linux Foundation does not let you override. Without that file, 1486 tests run and `testMapKeyPathReflection` fails, here and upstream.

## License

The names, documentation and code of OpenCombine are Sergej Jaskiewicz's and OpenCombine's contributors', under the MIT licence in `LICENSE`. This package's own code is under AGPL 3.0 only, in `LICENSE.md`.
