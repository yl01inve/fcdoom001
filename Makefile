ROM = fcdoom001.nes
all: $(ROM)
build/map.bin: tools/mapdata.py tools/doom1.wad
	mkdir -p build
	python3 tools/mapdata.py
build/chr.bin build/data.inc build/charmap.inc: tools/art.py build/map.bin
	mkdir -p build
	python3 tools/art.py
$(ROM): src/main.s src/nes.cfg build/chr.bin build/data.inc build/charmap.inc build/map.bin
	mkdir -p build
	ca65 -g src/main.s -o build/main.o -I src -I build --bin-include-dir build
	ld65 -C src/nes.cfg build/main.o -o $@ -Ln build/labels.txt -m build/map.txt
	mkdir -p docs/demo
	cp $(ROM) docs/demo/
test: $(ROM)
	node tools/test.js
clean:
	rm -rf build $(ROM)
.PHONY: all test clean
