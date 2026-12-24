#!/bin/bash
# tools/try.sh name minutes seeds [--set a=b ...]: run a copy of the lab on many seeds and tell the story
cd "$(dirname "$0")/.."; n=$1; m=$2; s=$3; shift 3; cp bin/lab.exe lab_out/lab_$n.exe
python tools/lab_run.py --jobs ${JOBS:-12} --lab "$(cygpath -m "$PWD")/lab_out/lab_$n.exe" --seeds $s --minutes $m --out lab_out/$n "$@" > lab_out/$n.log && python tools/story.py lab_out/$n
