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

	;xor rdx, rdx		;находим координаты середины экрана
	;mov rcx, 2
	;div rcx
	;mov r9, rax 		;загружаем середину по y в r9
	;xor rdx, rdx
	;mov rax,r8
	;div rcx
	;mov r8, rax		;загружаем середину по x в r8

	call noecho

	xor rdi, rdi            ;подготавливаем входные параметры для вызова move
        mov rsi, r14
	dec rsi

	mov r13, 0x120
	xor r12, r12

	.loop:	
		cmp rsi, 0
		jl .new_y	
	
		cmp rsi, r14
		jae .new_y

		cmp rdi, r15
		jae .new_color
		
		push rsi
		push rdi
	
		call move ;перемещаем курсор в середину экрана
	
		mov rdi, r13
		call addch		;выводим сообщение в текущй позиции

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
		jmp .loop
		@@:
		dec rsi
		jmp .loop
	
	.new_y:
		xor r12, 1        ; 0→1, 1→0

		test r12, r12
		jnz @f
		mov rsi, r14
		dec rsi		
		inc rdi
		jmp .loop
		@@:
		mov rsi, 0
		inc rdi
		jmp .loop

	.new_color:
		mov rsi, r14
		dec rsi
		xor rdi, rdi
		xor r12, r12		

		cmp r13, 0x120
		je @f
		mov r13, 0x120
		jmp .loop
		@@:
		mov r13, 0x220
                jmp .loop

        .done:
                call endwin             ;закрываем экран, возвращаемся в обычный режим
                call exit                       ;используем встроенную в ncurses функцию выхода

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
