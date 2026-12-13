#!/bin/sh
# scripts/bound.sh <seconds> <command> [<arg>...]: runs the command, its
# stdin /dev/null, and answers its exit code. Past <seconds> it ends the
# command red instead, exit 124, first saying on stderr what still runs
# under it: each test executable moon runs, by its package and the files
# moon gave it, and each process, with what it waits on. moon gives no test
# a time bound of its own, and a test that never ends would otherwise hold
# the gate silent until the gate's own limit; the gate runs its tests
# through this.
set -u
if [ $# -lt 2 ]; then
    echo "usage: scripts/bound.sh <seconds> <command> [<arg>...]" >&2
    exit 2
fi
bound=$1
shift
# A test a gate runs reads nothing: stdin from a terminal, or a pipe nothing
# closes, would hold a child that reads it forever.
"$@" </dev/null &
pid=$!
start=$(date +%s)
while kill -0 "$pid" 2>/dev/null; do
    if [ $(($(date +%s) - start)) -ge "$bound" ]; then
        # The command and every process under it, listed before any ends,
        # as one ended leaves its children to init.
        tree=$(ps -Ao pid=,ppid=,etime=,stat=,command= | awk -v root="$pid" '
            { line[$1] = $0; parent[$1] = $2 }
            END {
                keep[root] = 1
                do {
                    grew = 0
                    for (p in parent)
                        if (!(p in keep) && (parent[p] in keep)) { keep[p] = 1; grew = 1 }
                } while (grew)
                for (p in keep) if (p in line) print line[p]
            }')
        echo "bound: \`$*\` passed its bound of $bound s; ended. What still ran under it:" >&2
        printf '%s\n' "$tree" | awk '{
            pid = $1; etime = $3; stat = $4
            $1 = $2 = $3 = $4 = ""; sub(/^ +/, "")
            print "  " pid " " etime " " stat " " $0
            # A test executable as moon runs one:
            # .../_build/<target>/<mode>/test/<package>/<name>.<kind>_test.exe <files>
            if (match($0, /\/_build\/[^ ]*\/test\/[^ ]*_test\.exe/)) {
                exe = substr($0, RSTART, RLENGTH)
                files = substr($0, RSTART + RLENGTH); sub(/^ +/, "", files)
                pkg = exe; sub(/^\/_build\/[^\/]*\/[^\/]*\/test\//, "", pkg); sub(/\/[^\/]*$/, "", pkg)
                running = running "bound: still running: the tests of " pkg " in " files "\n"
            }
        } END { printf "%s", running }' >&2
        pids=$(printf '%s\n' "$tree" | awk '{ print $1 }')
        # shellcheck disable=SC2086 # one pid per word
        kill -TERM $pids 2>/dev/null
        sleep 2
        # shellcheck disable=SC2086
        kill -KILL $pids 2>/dev/null
        exit 124
    fi
    sleep 1
done
wait "$pid"
