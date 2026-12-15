set -eu
sh build.sh
swiftc Sources/MacOSCalendar/DateParser.swift Tests/DateParserChecks.swift -o .build/check
.build/check
exe=.build/release/macos-calendar
test "$("$exe" --version)" = "macos-calendar 1.0.0"
"$exe" auth --help | grep status
"$exe" auth invalid 2>/dev/null && exit 1 || test $? = 2
