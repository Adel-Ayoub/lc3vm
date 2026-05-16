const std = @import("std");
const posix = std.posix;

var orig: posix.termios = undefined;
var active: bool = false;

pub fn enterRawMode() !void {
    const fd = std.io.getStdIn().handle;
    if (!std.posix.isatty(fd)) return;
    orig = try posix.tcgetattr(fd);
    var raw = orig;
    raw.lflag.ICANON = false;
    raw.lflag.ECHO = false;
    try posix.tcsetattr(fd, .NOW, raw);
    active = true;
}

pub fn leaveRawMode() void {
    if (!active) return;
    const fd = std.io.getStdIn().handle;
    posix.tcsetattr(fd, .NOW, orig) catch {};
    active = false;
}

pub fn keyPressed() bool {
    const fd = std.io.getStdIn().handle;
    var pfd = [_]posix.pollfd{.{ .fd = fd, .events = posix.POLL.IN, .revents = 0 }};
    const n = posix.poll(&pfd, 0) catch return false;
    return n > 0;
}

pub fn readByte() u16 {
    var b: [1]u8 = undefined;
    const fd = std.io.getStdIn().handle;
    const n = posix.read(fd, &b) catch return 0;
    if (n == 0) return 0;
    return b[0];
}
