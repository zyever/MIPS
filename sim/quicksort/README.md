# Quick-sort RTL simulation

This test runs the real `mips` core with the real `exmemory` module. It feeds
three signed 8-bit values (`5`, `-2`, `3`) through the switch/key inputs, then
checks the sorted RAM contents, display digits, navigation, and wraparound.

## Requirements

- Icarus Verilog (`iverilog` and `vvp`)
- Python 3

## Run

From the repository root:

```sh
cd sim/quicksort
python3 assemble.py
iverilog -g2012 -s tb_quicksort -o simv -f files.f
vvp simv
```

The assembler reads `asm/quick_sort.asm` and writes `sim/quicksort/quicksort.hex`.
Run `vvp` from this directory because `exmemory.v` loads `quicksort.hex` using a
working-directory-relative path.

On success, the simulation prints the sorted values `-2, 3, 5` and exits with
`PASS`. A timeout or `$fatal` is a test failure; the timeout message includes
the current PC, instruction, controller state, and memory address.

## Current RTL note

The testbench uses the actual `exmemory` module, not a substitute memory model.
The CPU sign-extends the `0xfffe`/`0xfffb` load offsets to `0xfffffffe` and
`0xfffffffb`, while `exmemory.v` compares against `0x0000fffe` and
`0x0000fffb`. Therefore the current RTL is expected to time out in the input
loop until the CPU and I/O address decoding are made consistent. The same
address mismatch applies to the LED stores at `0xfff9`.

The testbench initializes the register file because it has no reset input;
this avoids unknown-value propagation in RTL simulation. It does not change
the synthesized design.
