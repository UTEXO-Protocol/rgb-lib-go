#!/usr/bin/env python3
"""Insert the native library search path in bindgen's actual CGo preamble."""
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
source = path.read_text()
old = '// #include <rgb_lib.h>\nimport "C"'
new = ('/*\n#cgo LDFLAGS: -lrgblibuniffi -L${SRCDIR}/lib -Wl,-rpath,${SRCDIR}/lib\n'
       '#include <rgb_lib.h>\n*/\nimport "C"')
if source.count(old) != 1:
    raise SystemExit('Unexpected CGo preamble in generated rgb_lib.go')
path.write_text(source.replace(old, new))
