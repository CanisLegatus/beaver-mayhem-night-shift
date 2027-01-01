#!/usr/bin/env python3
"""Protocol transport test fixture only, NOT a game engine or runtime resource."""
import os
import sys
import time

protocol = "gtp" if "gtp" in sys.argv else ""
mode = os.getenv("NS_ENGINE_TEST_MODE", "")
position = ""

def write(text, stream=sys.stdout):
    stream.write(text)
    stream.flush()

for raw_line in sys.stdin:
    line = raw_line.strip()
    if line == "fragment":
        write("part")
        continue
    if line == "finish":
        write("ial\r\nnext\n")
        write("diagnostic", sys.stderr)
        continue
    if line == "die":
        write("test child exit\n", sys.stderr)
        sys.exit(7)
    if line == "quit":
        break
    if line == "uci":
        protocol = "uci"
        write("id name Stockfish 19\nuciok\n")
    elif line == "usi":
        protocol = "usi"
        write("id name transport-test-usi\nusiok\n")
    elif line == "isready":
        if mode != "stall":
            write("readyok\n")
    elif line.startswith("position "):
        position = line
    elif line == "d":
        write("Fen: rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1\nCheckers:\n")
    elif line == "go perft 1":
        write("e2e4: 1\nNodes searched: 1\n")
    elif line.startswith("go movetime"):
        if mode == "illegal":
            write("bestmove invalid\n")
        elif protocol == "usi":
            write("info depth 1 nodes 10 score cp 5 pv 7g7f\nbestmove 7g7f\n")
        else:
            write("info depth 1 nodes 10\nbestmove " + ("a4a5" if "rnbakabnr" in position else "e2e4") + "\n")
    elif protocol == "gtp":
        number, command = line.split(" ", 1)
        if command == "stall":
            continue
        if command == "die":
            write("test child exit\n", sys.stderr)
            sys.exit(8)
        if command == "oversized":
            write("x" * 70000)
            continue
        if command == "reject":
            write("?" + number + " illegal\r\n\r\n")
            continue
        write("=" + number + " ")
        time.sleep(0.03)
        write(("transport-test-gtp" if command == "version" else "ok") + "\r\n\r\n")
