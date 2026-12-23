#if canImport(OpenCombine_Helpers_Shims)
    import OpenCombine_Helpers_Shims
#endif

public protocol ObservableObject: AnyObject {

    associatedtype ObjectWillChangePublisher: Publisher = ObservableObjectPublisher
    where ObjectWillChangePublisher.Failure == Never

    var objectWillChange: ObjectWillChangePublisher { get }
}

private protocol _ObservableObjectProperty {
    var objectWillChange: ObservableObjectPublisher? { get nonmutating set }
}

#if swift(>=5.1)
    extension Published: _ObservableObjectProperty {}

    extension ObservableObject where ObjectWillChangePublisher == ObservableObjectPublisher {

        public var objectWillChange: ObservableObjectPublisher {
            var installedPublisher: ObservableObjectPublisher?
            var reflection: Mirror? = Mirror(reflecting: self)
            while let aClass = reflection {
                for (_, property) in aClass.children {
                    guard let property = property as? any _ObservableObjectProperty else {
                        continue
                    }

                    if let alreadyInstalledPublisher = property.objectWillChange {
                        installedPublisher = alreadyInstalledPublisher
                        break
                    }

                    var lazilyCreatedPublisher: ObjectWillChangePublisher {
                        if let publisher = installedPublisher {
                            return publisher
                        }
                        let publisher = ObservableObjectPublisher()
                        installedPublisher = publisher
                        return publisher
                    }

                    property.objectWillChange = lazilyCreatedPublisher

                }
                reflection = aClass.superclassMirror
            }
            return installedPublisher ?? ObservableObjectPublisher()
        }
    }

#endif
