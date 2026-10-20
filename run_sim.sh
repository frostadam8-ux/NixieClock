#!/bin/sh
# Compile and run the self-checking testbench with GHDL.
#   sudo apt-get install ghdl     (or https://github.com/ghdl/ghdl/releases)
#   ./run_sim.sh                  add --wave=wave.ghw to view it in GTKWave
set -e
here=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
# The sources have no .vhd extension, so give GHDL copies that do.
cp "$here/main" "$work/main.vhd"
cp "$here/testbench" "$work/testbench.vhd"
cd "$work"
ghdl -a --std=08 -fsynopsys main.vhd testbench.vhd
ghdl -e --std=08 -fsynopsys NixieClockFPGA250Code_tb
ghdl -r --std=08 -fsynopsys NixieClockFPGA250Code_tb --ieee-asserts=disable-at-0 "$@" \
  | tee "$here/sim.log"
grep -q "TESTBENCH PASSED" "$here/sim.log"
