# The SwiftUI Web tests this branch adds, natively on Linux.
cd /w/web/swiftui-web; swift test --scratch-path /w/native-tests --filter RepresentableTests 2>&1 | tail -60
