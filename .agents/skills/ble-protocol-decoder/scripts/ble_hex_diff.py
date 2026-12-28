#!/usr/bin/env python3
"""Differential hex frame & checksum analyzer for BLE protocol reverse engineering."""

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any


def parse_hex_bytes(raw: str) -> list[int]:
    cleaned = re.sub(r"0x", "", raw.strip(), flags=re.IGNORECASE)
    cleaned = re.sub(r"[^0-9a-fA-F]", "", cleaned)
    if len(cleaned) == 0 or len(cleaned) % 2 != 0:
        raise ValueError(f"Invalid hex string (must contain even number of hex chars): {raw!r}")
    return [int(cleaned[i : i + 2], 16) for i in range(0, len(cleaned), 2)]


def parse_labeled_frame(spec: str, index: int) -> tuple[str, list[int]]:
    if "=" in spec:
        label, raw = spec.split("=", 1)
        return label.strip() or f"frame_{index}", parse_hex_bytes(raw)
    return f"frame_{index}", parse_hex_bytes(spec)


def crc16_modbus(data: list[int]) -> int:
    crc = 0xFFFF
    for b in data:
        crc ^= b
        for _ in range(8):
            if crc & 1:
                crc = (crc >> 1) ^ 0xA001
            else:
                crc >>= 1
    return crc & 0xFFFF


def detect_checksums(frames: list[tuple[str, list[int]]]) -> list[dict[str, Any]]:
    checks: list[tuple[str, Any]] = [
        ("sum8_last_byte", lambda b: len(b) >= 2 and (sum(b[:-1]) & 0xFF) == b[-1]),
        ("twos_complement_sum8_last_byte", lambda b: len(b) >= 2 and ((-sum(b[:-1])) & 0xFF) == b[-1]),
        (
            "xor8_last_byte",
            lambda b: len(b) >= 2 and _xor_all(b[:-1]) == b[-1],
        ),
        (
            "crc16_modbus_le_last_2_bytes",
            lambda b: len(b) >= 4
            and (crc16_modbus(b[:-2]) & 0xFF) == b[-2]
            and ((crc16_modbus(b[:-2]) >> 8) & 0xFF) == b[-1],
        ),
        (
            "crc16_modbus_be_last_2_bytes",
            lambda b: len(b) >= 4
            and ((crc16_modbus(b[:-2]) >> 8) & 0xFF) == b[-2]
            and (crc16_modbus(b[:-2]) & 0xFF) == b[-1],
        ),
    ]
    matches: list[dict[str, Any]] = []
    for name, fn in checks:
        passed = sum(1 for _, b in frames if fn(b))
        if passed > 0:
            matches.append({"algorithm": name, "matched_frames": passed, "total_frames": len(frames)})
    return matches


def _xor_all(data: list[int]) -> int:
    acc = 0
    for v in data:
        acc ^= v
    return acc


def detect_length_candidates(frames: list[tuple[str, list[int]]]) -> list[dict[str, Any]]:
    min_len = min(len(b) for _, b in frames)
    candidates: list[dict[str, Any]] = []
    for idx in range(min(min_len, 16)):
        relations = {
            "equals_total_len": all(b[idx] == len(b) for _, b in frames),
            "equals_remaining_bytes_after_idx": all(b[idx] == len(b) - idx - 1 for _, b in frames),
            "equals_payload_after_8b_header": all(len(b) > 8 and b[idx] == len(b) - 8 for _, b in frames),
            "equals_payload_plus_1_after_8b_header": all(len(b) > 8 and b[idx] == len(b) - 7 for _, b in frames),
        }
        matched = [k for k, v in relations.items() if v]
        if matched:
            candidates.append({"offset": idx, "relations": matched})
    return candidates


def analyze_frames(
    frames: list[tuple[str, list[int]]],
    bitpack_offset: int | None = None,
) -> dict[str, Any]:
    lengths = [len(b) for _, b in frames]
    min_len = min(lengths)
    max_len = max(lengths)

    constant_offsets: list[dict[str, Any]] = []
    sequence_candidates: list[dict[str, Any]] = []
    variable_offsets: list[dict[str, Any]] = []

    for idx in range(min_len):
        col = [b[idx] for _, b in frames]
        if len(set(col)) == 1:
            constant_offsets.append({"offset": idx, "hex": f"{col[0]:02x}", "dec": col[0]})
            continue

        is_seq = len(col) >= 2 and all(((col[i] + 1) & 0xFF) == col[i + 1] for i in range(len(col) - 1))
        entry = {
            "offset": idx,
            "values": [
                {
                    "label": frames[i][0],
                    "hex": f"{col[i]:02x}",
                    "dec": col[i],
                    "bin": f"{col[i]:08b}",
                }
                for i in range(len(frames))
            ],
        }
        if is_seq:
            sequence_candidates.append(entry)
        else:
            variable_offsets.append(entry)

    result: dict[str, Any] = {
        "frame_count": len(frames),
        "lengths": {label: len(b) for label, b in frames},
        "same_length": min_len == max_len,
        "compared_prefix_bytes": min_len,
        "constant_offsets": constant_offsets,
        "sequence_candidates": sequence_candidates,
        "variable_offsets": variable_offsets,
        "length_field_candidates": detect_length_candidates(frames),
        "checksum_candidates": detect_checksums(frames),
    }

    if bitpack_offset is not None:
        splits: list[dict[str, Any]] = []
        for label, b in frames:
            if bitpack_offset + 1 < len(b):
                be16 = (b[bitpack_offset] << 8) | b[bitpack_offset + 1]
                le16 = (b[bitpack_offset + 1] << 8) | b[bitpack_offset]
                splits.append(
                    {
                        "label": label,
                        "hex": f"{b[bitpack_offset]:02x} {b[bitpack_offset + 1]:02x}",
                        "u16_be": be16,
                        "u16_le": le16,
                        "be_split_9_7": {"hi9": be16 >> 7, "lo7": be16 & 0x7F},
                        "be_split_10_6": {"hi10": be16 >> 6, "lo6": be16 & 0x3F},
                        "be_split_12_4": {"hi12": be16 >> 4, "lo4": be16 & 0x0F},
                    }
                )
        result["bitpack_inspection"] = {"offset": bitpack_offset, "frames": splits}

    return result


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Align and diff captured BLE hex frames to infer protocol fields and checksums."
    )
    parser.add_argument(
        "--frame",
        action="append",
        default=[],
        help="Labeled or raw hex frame, e.g. 'red=e5 03 00 64 64'. Repeatable.",
    )
    parser.add_argument(
        "--input",
        type=Path,
        help="Optional text file containing one 'label=hex' or raw hex frame per line.",
    )
    parser.add_argument(
        "--bitpack",
        type=int,
        default=None,
        help="Optional byte offset to inspect 16-bit BE/LE and bit-packed splits.",
    )
    parser.add_argument(
        "--output",
        type=Path,
        required=True,
        help="Path to write JSON analysis report.",
    )
    args = parser.parse_args()

    specs: list[str] = list(args.frame)
    if args.input:
        if not args.input.exists():
            print(f"ERROR: input file not found: {args.input}", file=sys.stderr)
            return 1
        for line in args.input.read_text(encoding="utf-8").splitlines():
            stripped = line.strip()
            if stripped and not stripped.startswith("#"):
                specs.append(stripped)

    if len(specs) < 2:
        print("ERROR: provide at least 2 frames via --frame or --input.", file=sys.stderr)
        return 1

    try:
        frames = [parse_labeled_frame(s, idx) for idx, s in enumerate(specs)]
    except ValueError as exc:
        print(f"ERROR: {exc}", file=sys.stderr)
        return 1

    report = analyze_frames(frames, bitpack_offset=args.bitpack)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")

    print(
        f"OK: analyzed {report['frame_count']} frames "
        f"(const={len(report['constant_offsets'])}, "
        f"seq={len(report['sequence_candidates'])}, "
        f"var={len(report['variable_offsets'])}) -> {args.output}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
