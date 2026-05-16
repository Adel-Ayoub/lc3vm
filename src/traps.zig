const std = @import("std");
const Cpu = @import("cpu.zig").Cpu;

pub const Trap = struct {
    pub const getc: u8 = 0x20;
    pub const out: u8 = 0x21;
    pub const puts: u8 = 0x22;
    pub const in: u8 = 0x23;
    pub const putsp: u8 = 0x24;
    pub const halt: u8 = 0x25;
};

pub fn run(cpu: *Cpu, code: u8) !void {
    const stdout = std.io.getStdOut().writer();
    const stdin = std.io.getStdIn().reader();

    switch (code) {
        Trap.getc => {
            const b = try stdin.readByte();
            cpu.reg[0] = b;
            cpu.updateFlags(0);
        },
        Trap.out => {
            try stdout.writeByte(@truncate(cpu.reg[0]));
        },
        Trap.puts => {
            var addr: u16 = cpu.reg[0];
            while (cpu.memory[addr] != 0) : (addr +%= 1) {
                try stdout.writeByte(@truncate(cpu.memory[addr]));
            }
        },
        Trap.in => {
            try stdout.writeAll("Enter a character: ");
            const b = try stdin.readByte();
            try stdout.writeByte(b);
            cpu.reg[0] = b;
            cpu.updateFlags(0);
        },
        Trap.putsp => {
            var addr: u16 = cpu.reg[0];
            while (cpu.memory[addr] != 0) : (addr +%= 1) {
                const w = cpu.memory[addr];
                try stdout.writeByte(@truncate(w & 0xFF));
                const hi: u8 = @truncate(w >> 8);
                if (hi != 0) try stdout.writeByte(hi);
            }
        },
        Trap.halt => {
            try stdout.writeAll("\nHALT\n");
            cpu.running = false;
        },
        else => return error.UnknownTrap,
    }
}
