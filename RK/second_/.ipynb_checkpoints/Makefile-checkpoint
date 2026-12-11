asm: second.asm
	fasm second.asm

build: asm
	ld second.o -o second

run: build
	./second $(var)

clean:
	rm -f second.o second

