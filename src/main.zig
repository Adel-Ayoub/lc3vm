const std = @import("std");
const Cpu = @import("cpu.zig").Cpu;
const terminal = @import("terminal.zig");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const args = try std.process.argsAlloc(allocator);
    defer std.process.argsFree(allocator, args);

    if (args.len < 2) {
        const stderr = std.io.getStdErr().writer();
        try stderr.print("usage: {s} <image.obj> [image2.obj]\n", .{args[0]});
        std.process.exit(1);
    }

    var cpu = Cpu.init();
    var i: usize = 1;
    while (i < args.len) : (i += 1) try cpu.loadImage(args[i]);

    try terminal.enterRawMode();
    defer terminal.leaveRawMode();

    cpu.run() catch |err| {
        terminal.leaveRawMode();
        const stderr = std.io.getStdErr().writer();
        try stderr.print("\nvm error: {s} at pc=0x{X:0>4}\n", .{ @errorName(err), cpu.pc });
        std.process.exit(2);
    };
}
