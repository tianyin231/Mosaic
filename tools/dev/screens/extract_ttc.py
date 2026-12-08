#!/usr/bin/env python3
"""从字体集合（.ttc）里取出一个字体，存成单独的 .otf（截图工具给 Flutter 测试加载中文字体用）。

用法：python3 extract_ttc.py <输入.ttc> <要的字体名，比如 "Noto Sans CJK SC"> <输出.otf>
只用标准库：照 OpenType 规范重写表目录，表的内容原样拷过去。
"""
import struct
import sys


def font_names(data, off):
    num_tables = struct.unpack_from(">H", data, off + 4)[0]
    for i in range(num_tables):
        tag, _, t_off, _ = struct.unpack_from(">4sIII", data, off + 12 + 16 * i)
        if tag != b"name":
            continue
        _, count, str_off = struct.unpack_from(">HHH", data, t_off)
        names = set()
        for j in range(count):
            pid, eid, _, nid, length, s_off = struct.unpack_from(
                ">HHHHHH", data, t_off + 6 + 12 * j
            )
            if nid != 1 or pid != 3:
                continue
            raw = data[t_off + str_off + s_off : t_off + str_off + s_off + length]
            names.add(raw.decode("utf-16-be", "replace"))
        return names
    return set()


def main():
    src, want, dst = sys.argv[1:4]
    data = open(src, "rb").read()
    if data[:4] != b"ttcf":
        sys.exit("不是 .ttc 文件")
    num_fonts = struct.unpack_from(">I", data, 8)[0]
    offsets = struct.unpack_from(">%dI" % num_fonts, data, 12)
    for off in offsets:
        if want not in font_names(data, off):
            continue
        sfnt, num_tables = struct.unpack_from(">IH", data, off)
        records = [
            struct.unpack_from(">4sIII", data, off + 12 + 16 * i)
            for i in range(num_tables)
        ]
        head = bytearray(data[off : off + 12])
        body = bytearray()
        start = 12 + 16 * num_tables
        dir_bytes = bytearray()
        for tag, checksum, t_off, length in records:
            dir_bytes += struct.pack(">4sIII", tag, checksum, start + len(body), length)
            body += data[t_off : t_off + length]
            body += b"\0" * ((4 - len(body) % 4) % 4)
        open(dst, "wb").write(bytes(head + dir_bytes + body))
        return
    sys.exit("没找到字体：" + want)


if __name__ == "__main__":
    main()
