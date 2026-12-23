"""Look at and change course files from the command line, one piece at a time.

The game picks up a saved change within a second, and only rebuilds what changed.

  python3 tools/course.py sandbox list [word]
  python3 tools/course.py sandbox get ramp-mid
  python3 tools/course.py sandbox set ramp-mid size=5,4,7 color=e08a7d
  python3 tools/course.py sandbox add crate-20 type=crate at=0,0.62,8
  python3 tools/course.py sandbox move cannon 2 0 -1.5      (move by, in metres)
  python3 tools/course.py sandbox remove crate-20

Always read the file fresh before writing, because the game writes to it too.
"""
import json
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")


def path_of(name):
    return os.path.join(ROOT, "courses", name + ".json")


def read(path):
    with open(path, encoding="utf-8") as file:
        return json.load(file)


def write(path, data):
    """One piece per line, the same way the game writes it."""
    ids = [piece["id"] for piece in data["pieces"]]
    twice = sorted({each for each in ids if ids.count(each) > 1})
    if twice:
        raise SystemExit("These ids are used twice: %s" % ", ".join(twice))
    lines = ["{"]
    for key, value in data.items():
        if key != "pieces":
            lines.append("\t%s: %s," % (json.dumps(key), json.dumps(value)))
    lines.append('\t"pieces": [')
    lines.append(",\n".join("\t\t" + json.dumps(piece) for piece in data["pieces"]))
    lines += ["\t]", "}", ""]
    with open(path, "w", encoding="utf-8", newline="\n") as file:
        file.write("\n".join(lines))


def parse(text):
    parts = [_number(part) for part in text.split(",")]
    return parts if len(parts) > 1 else parts[0]


def _number(text):
    if text in ("true", "false"):
        return text == "true"
    # Colours such as 304050 are text, not numbers.
    if len(text) == 6 and "." not in text and "-" not in text:
        return text
    try:
        return float(text)
    except ValueError:
        return text


def main(args):
    if len(args) < 2:
        raise SystemExit(__doc__)
    path, verb, rest = path_of(args[0]), args[1], args[2:]
    data = read(path)
    pieces = data["pieces"]
    if verb == "list":
        for piece in pieces:
            line = json.dumps(piece)
            if not rest or rest[0] in line:
                print(line)
        return
    found = next((piece for piece in pieces if piece["id"] == rest[0]), None)
    if verb == "add":
        if found:
            raise SystemExit("%s already exists" % rest[0])
        found = {"id": rest[0]}
        pieces.append(found)
    elif found is None:
        raise SystemExit("There is no piece called %s" % rest[0])
    if verb in ("set", "add"):
        for pair in rest[1:]:
            key, value = pair.split("=", 1)
            if value == "":
                found.pop(key, None)
            else:
                found[key] = parse(value)
    elif verb == "move":
        found["at"] = [round(a + float(b), 3) for a, b in zip(found["at"], rest[1:4])]
    elif verb == "remove":
        pieces.remove(found)
    elif verb != "get":
        raise SystemExit(__doc__)
    print(json.dumps(found))
    if verb != "get":
        write(path, data)


if __name__ == "__main__":
    main(sys.argv[1:])
