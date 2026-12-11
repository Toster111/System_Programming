first_asm: first.asm
	fasm first.asm

rnd_c: rnd.c
	gcc -c rnd.c -o rnd.o

mydelay_c: mydelay.c
	gcc -c mydelay.c -o mydelay.o

build: first_asm rnd_c mydelay_c
	ld first.o rnd.o mydelay.o -lc -lncurses -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o first

run: build
	./first $(var)

clean:
	rm -f *.o
