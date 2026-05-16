# lc3vm

A tiny LC-3 virtual machine written in Zig

LC-3 is a 16-bit teaching CPU 

## Build

```sh
make           # or: zig build
```

## Run

```sh
make 2048      
make rogue     
# or directly:
./zig-out/bin/lc3vm path/to/program.obj [more.obj ..]
```
