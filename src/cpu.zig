const std = @import("std");
const terminal = @import("terminal.zig");
const traps = @import("traps.zig");

pub const Flag = struct {
    pub const pos: u16 = 1 << 0;
    pub const zro: u16 = 1 << 1;
    pub const neg: u16 = 1 << 2;
};

pub const MMR = struct {
    pub const kbsr: u16 = 0xFE00;
    pub const kbdr: u16 = 0xFE02;
};

pub const Cpu = struct {
    memory: [65536]u16 = .{0} ** 65536,
    reg: [8]u16 = .{0} ** 8,
    pc: u16 = 0x3000,
    cond: u16 = Flag.zro,
    running: bool = true,

    pub fn init() Cpu {
        return .{};
    }

    pub fn loadImage(self: *Cpu, path: []const u8) !void {
        const file = try std.fs.cwd().openFile(path, .{});
        defer file.close();

        var hdr: [2]u8 = undefined;
        const hn = try file.readAll(&hdr);
        if (hn < 2) return error.ShortImage;
        const origin: u16 = (@as(u16, hdr[0]) << 8) | hdr[1];

        var addr: u16 = origin;
        var buf: [2]u8 = undefined;
        while (true) {
            const n = try file.readAll(&buf);
            if (n == 0) break;
            if (n < 2) return error.OddImageBytes;
            self.memory[addr] = (@as(u16, buf[0]) << 8) | buf[1];
            addr +%= 1;
        }
        self.pc = origin;
    }

    fn signExtend(x: u16, bit_count: u4) u16 {
        const sign_bit: u16 = @as(u16, 1) << @as(u4, @intCast(bit_count - 1));
        if ((x & sign_bit) != 0) {
            const width_mask: u16 = (@as(u16, 1) << @as(u4, @intCast(bit_count))) -% 1;
            return x | ~width_mask;
        }
        return x;
    }

    pub fn updateFlags(self: *Cpu, r: u3) void {
        const v = self.reg[r];
        if (v == 0) {
            self.cond = Flag.zro;
        } else if ((v >> 15) != 0) {
            self.cond = Flag.neg;
        } else {
            self.cond = Flag.pos;
        }
    }

    pub fn memRead(self: *Cpu, addr: u16) u16 {
        if (addr == MMR.kbsr) {
            if (terminal.keyPressed()) {
                self.memory[MMR.kbsr] = 1 << 15;
                self.memory[MMR.kbdr] = terminal.readByte();
            } else {
                self.memory[MMR.kbsr] = 0;
            }
        }
        return self.memory[addr];
    }

    pub fn memWrite(self: *Cpu, addr: u16, val: u16) void {
        self.memory[addr] = val;
    }

    pub fn run(self: *Cpu) !void {
        while (self.running) try self.step();
    }

    pub fn step(self: *Cpu) !void {
        const instr = self.memRead(self.pc);
        self.pc +%= 1;
        const op: u4 = @truncate(instr >> 12);

        switch (op) {
            // ADD
            0x1 => {
                const dr: u3 = @truncate(instr >> 9);
                const sr1: u3 = @truncate(instr >> 6);
                if (((instr >> 5) & 1) == 1) {
                    const imm = signExtend(instr & 0x1F, 5);
                    self.reg[dr] = self.reg[sr1] +% imm;
                } else {
                    const sr2: u3 = @truncate(instr);
                    self.reg[dr] = self.reg[sr1] +% self.reg[sr2];
                }
                self.updateFlags(dr);
            },
            // AND
            0x5 => {
                const dr: u3 = @truncate(instr >> 9);
                const sr1: u3 = @truncate(instr >> 6);
                if (((instr >> 5) & 1) == 1) {
                    const imm = signExtend(instr & 0x1F, 5);
                    self.reg[dr] = self.reg[sr1] & imm;
                } else {
                    const sr2: u3 = @truncate(instr);
                    self.reg[dr] = self.reg[sr1] & self.reg[sr2];
                }
                self.updateFlags(dr);
            },
            // NOT
            0x9 => {
                const dr: u3 = @truncate(instr >> 9);
                const sr: u3 = @truncate(instr >> 6);
                self.reg[dr] = ~self.reg[sr];
                self.updateFlags(dr);
            },
            // BR
            0x0 => {
                const flags: u16 = (instr >> 9) & 0x7;
                const off = signExtend(instr & 0x1FF, 9);
                if ((flags & self.cond) != 0) self.pc +%= off;
            },
            // JMP / RET (RET is JMP R7)
            0xC => {
                const base: u3 = @truncate(instr >> 6);
                self.pc = self.reg[base];
            },
            // JSR / JSRR
            0x4 => {
                self.reg[7] = self.pc;
                if (((instr >> 11) & 1) == 1) {
                    const off = signExtend(instr & 0x7FF, 11);
                    self.pc +%= off;
                } else {
                    const base: u3 = @truncate(instr >> 6);
                    self.pc = self.reg[base];
                }
            },
            // LD
            0x2 => {
                const dr: u3 = @truncate(instr >> 9);
                const off = signExtend(instr & 0x1FF, 9);
                self.reg[dr] = self.memRead(self.pc +% off);
                self.updateFlags(dr);
            },
            // LDI
            0xA => {
                const dr: u3 = @truncate(instr >> 9);
                const off = signExtend(instr & 0x1FF, 9);
                self.reg[dr] = self.memRead(self.memRead(self.pc +% off));
                self.updateFlags(dr);
            },
            // LDR
            0x6 => {
                const dr: u3 = @truncate(instr >> 9);
                const base: u3 = @truncate(instr >> 6);
                const off = signExtend(instr & 0x3F, 6);
                self.reg[dr] = self.memRead(self.reg[base] +% off);
                self.updateFlags(dr);
            },
            // LEA
            0xE => {
                const dr: u3 = @truncate(instr >> 9);
                const off = signExtend(instr & 0x1FF, 9);
                self.reg[dr] = self.pc +% off;
                self.updateFlags(dr);
            },
            // ST
            0x3 => {
                const sr: u3 = @truncate(instr >> 9);
                const off = signExtend(instr & 0x1FF, 9);
                self.memWrite(self.pc +% off, self.reg[sr]);
            },
            // STI
            0xB => {
                const sr: u3 = @truncate(instr >> 9);
                const off = signExtend(instr & 0x1FF, 9);
                self.memWrite(self.memRead(self.pc +% off), self.reg[sr]);
            },
            // STR
            0x7 => {
                const sr: u3 = @truncate(instr >> 9);
                const base: u3 = @truncate(instr >> 6);
                const off = signExtend(instr & 0x3F, 6);
                self.memWrite(self.reg[base] +% off, self.reg[sr]);
            },
            // TRAP
            0xF => {
                self.reg[7] = self.pc;
                try traps.run(self, @truncate(instr & 0xFF));
            },
            // RTI (0x8) and RES (0xD) are not used in unprivileged LC-3
            0x8, 0xD => return error.BadOpcode,
        }
    }
};

test "sign extend positive stays positive" {
    try std.testing.expectEqual(@as(u16, 0x000F), Cpu.signExtend(0x000F, 5));
}

test "sign extend negative fills high bits" {
    try std.testing.expectEqual(@as(u16, 0xFFFF), Cpu.signExtend(0x001F, 5));
    try std.testing.expectEqual(@as(u16, 0xFFFE), Cpu.signExtend(0x001E, 5));
}
