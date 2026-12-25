first_asm: first.asm
	fasm first.asm

lab_6_asm: lab_6.asm
	fasm lab_6.asm

delay_c: delay.c
	gcc -c delay.c -o delay.o

build_1: lab_6_asm delay_c
	ld lab_6.o delay.o -lc -lncurses -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o lab_6

second_asm: second.asm
	fasm second.asm

build_2: second_asm
	ld second.o delay.o -lc -lncurses -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o second


build: first_asm delay_c
	ld first.o delay.o -lc -dynamic-linker /lib64/ld-linux-x86-64.so.2 -o first

clean:
	rm -f *.o
