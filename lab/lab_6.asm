	;; example5_2.asm
	format ELF64

	public _start
	;; Указываем необходимые внешние функции из библиотки ncurses
	extrn initscr
	extrn addch
	extrn refresh
	extrn getch
	extrn endwin
	extrn exit
	extrn stdscr
	extrn getmaxx
	extrn getmaxy
	extrn move
	extrn mydelay
	extrn noecho
	extrn init_pair
	extrn start_color
	extrn nodelay

	section '.bss'

	first_x rq 1
	first_y rq 1

	second_x rq 1
        second_y rq 1

	x_max rq 1
	y_max rq 1

	mode rq 1

	section '.data'

	hello dq 0x20
	time dq 5000

	section '.text' executable

_start:
	call initscr
	mov rdi, [stdscr] 	;загружаем экран в rdi для вызова getmaxx
	mov rsi, 1
        call nodelay          ; ← ключевая строка
	call getmaxx
	mov r14, rax		;сохраняем максимальный размер по x в регистре r8
	call getmaxy
	mov r15, rax 		;сохраняем максимальный размер по y в регистре r9
        mov [second_x], 0
	dec rax
        mov [second_y], rax
	inc rax

	push rax
	
	call start_color	
	
	;; Пара №1
	mov rdx, 0x1    ; background = 1 (COLOR_RED)
	mov rsi, 0x0    ; foreground = 0 (COLOR_BLACK)
	mov rdi, 0x1    ; номер пары = 1
	call init_pair

	;; Пара №2
        mov rdx, 0x2    ; background = 2 (COLOR_GEEN)
        mov rsi, 0x0    ; foreground = 0 (COLOR_BLACK)
        mov rdi, 0x2    ; номер пары = 2
        call init_pair

	pop rax
	xor rdx, rdx		;находим координаты середины экрана
	mov rcx, 2
	div rcx
	mov [y_max], rax 		;загружаем середину по y в r9
	xor rdx, rdx
	mov rax, r14
	div rcx
	mov [x_max], rax		;загружаем середину по x в r8
	dec [x_max]

	call noecho

	xor rdi, rdi      ;подготавливаем входные параметры для вызова move
        mov rsi, r14
	
	mov [first_x], rsi
	mov [first_y], rdi
	
	dec rsi

	mov r13, 0x120
	xor r12, r12

	mov [mode], 0

	.loop:	
		cmp rsi, 0
		jl .new_y	
	
		cmp rsi, r14 
		jae .new_y
		
		cmp rdi, r15
		jne @f
		mov [mode], 0
		call color
		jmp .new_color
		@@:
		
		mov rax, [mode]
		test rax, rax
		jnz @f
		cmp rdi, [y_max]
                jne @f
                cmp rsi, [x_max]
		jne @f
		mov [mode], 1
		jmp .new_color
                @@:

		push rsi
		push rdi
	
		call move ;перемещаем курсор в середину экрана
	
		mov rdi, r13
		call addch		;выводим сообщение в текущй позиции
		
		call color

		mov rsi, [second_x]
		mov rdi, [second_y]

		call move

                mov rdi, r13
                call addch              ;выводим сообщение в текущй позиции

                call color

		mov rdi, [time]
        	call mydelay

		call refresh		;обновляем экран для визуализации изменений
		
		call getch ;ожидаем ввода любого символа
		cmp rax, 'r'
		je .done

		cmp rax, 'h'
		jne .nup
		call up
		.nup:

		pop rdi
		pop rsi

		test r12, r12
		jz @f
		inc rsi
		dec [second_x]
		jmp .loop
		@@:
		dec rsi
		inc [second_x]
		jmp .loop
	
	.new_y:
		xor r12, 1        ; 0→1, 1→0

		test r12, r12
		jnz @f
		mov rsi, r14
		dec rsi		
		inc rdi
		
		mov rax, [second_y]
                dec rax
                mov [second_y], rax
                mov [second_x], 0

		jmp .loop
		@@:
		mov rsi, 0
		inc rdi

		mov rax, [second_y]
                dec rax
                mov [second_y], rax
                mov [second_x], r14
                dec [second_x]

		jmp .loop

	.new_color:
		push rdi
		push rsi

		call move

		mov rax, [mode]	
		test rax, rax
		jz @f
		mov r13, 0x020

		call addch              ;выводим сообщение в текущй позиции
		


                mov rdi, [time]
                call mydelay

                call refresh

		pop rsi
		pop rdi

		dec rsi
                inc [second_x]

		jmp .loop
		@@:
		
		mov rsi, r14
		dec rsi
		xor rdi, rdi
		xor r12, r12		
		
		mov [second_x], 0
		mov [second_y], r15
		dec [second_y]

		call color
                jmp .loop

        .done:
                call endwin             ;закрываем экран, возвращаемся в обычный режим
                call exit                       ;используем встроенную в ncurses функцию выхода

color:
	mov rax, [mode]
	test rax, rax
	jz @f
	ret
	@@:
	cmp r13, 0x120
        je @f
        mov r13, 0x120
        ret
        @@:
        mov r13, 0x220
        ret

up:
	mov rax, [time]
	cmp rax, 1000
	jl @f
	mov rcx, 10
	xor rdx, rdx
	div rcx
	mov [time], rax
	ret
	@@:
	mov [time], 100000
	ret
