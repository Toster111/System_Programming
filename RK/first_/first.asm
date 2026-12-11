;;example6.asm
format ELF64

	public _start

	extrn initscr
	extrn start_color
	extrn init_pair
	extrn getmaxx
	extrn getmaxy
	extrn raw
	extrn noecho
	extrn keypad
	extrn stdscr
	extrn move
	extrn getch
	extrn clear
	extrn addch
	extrn refresh
	extrn endwin
	extrn exit
	extrn color_pair
	extrn insch
	extrn cbreak
	extrn timeout
	extrn mydelay
	extrn setrnd
	extrn get_random


	section '.bss' writable
	
	xmax dq 1
	ymax dq 1
	rand_x dq 1
	rand_y dq 1
	palette dq 1
	count dq 1
	command dq 1

	section '.data' writable

	digit db '0123456789'
	command_max dq 8 ; Максимальное кол-во различных направлений движения курсора

	section '.text' executable
	
_start:
	;; Инициализация
	call initscr

	;; Размеры экрана
	xor rdi, rdi
	mov rdi, [stdscr]
	call getmaxx
	mov [xmax], rax
	call getmaxy
	mov [ymax], rax

	call start_color

	;; Синий цвет
	mov rdx, 0x4
	mov rsi,0x0
	mov rdi, 0x1
	call init_pair

	;; Зелёный цвет
	mov rdx, 0x2
        mov rsi,0x0
        mov rdi, 0x3
        call init_pair

	;; Черный цвет
	mov rdx, 0x0
	mov rsi,0xf
	mov rdi, 0x2
	call init_pair

	call refresh
	call noecho
	call cbreak
	call setrnd

	;; Начальная инициализация палитры
	mov rax, 0x320
	mov [palette], rax
	mov [count], 0

	;; Выбираем случайную позицию по осям x, y

	call get_random
        xor rdx, rdx
        mov rcx, [xmax]
        div rcx
        mov [rand_x], rdx

        call get_random
        xor rdx, rdx
        mov rcx, [ymax]
        div rcx
        mov [rand_y], rdx
        
	;; Главный цикл программы
mloop:
    ;; Выбираем случайное направление по осям x, y
	call get_random
	xor rdx, rdx
	mov rcx, [command_max]
	div rcx
	mov [command], rdx
	
	mov rdi, [rand_y]
        mov rsi, [rand_x]
	call move
	mov rdi, 0x220
	call addch

	call check
	
	;; Перемещаем курсор в позицию позицию
	mov rdi, [rand_y]
	mov rsi, [rand_x]

	call move

	mov rdi, [palette]       ;рисуем с текущим цветом
        call addch

	;; Задержка
	mov rdi, 100000
	call mydelay

	;; Обновляем экран
	call refresh

    
    ;;Задаем таймаут для getch
	mov rdi, 1
	call timeout
	call getch
    
    ;;Анализируем нажатую клавишу
	cmp rax, 'q'
	je next
	jmp mloop
next:
	call endwin
        xor rdi, rdi
	call exit

color:
	mov r13, [palette]
	cmp [palette], 0x120
        je @f
        mov [palette], 0x120
        ret
        @@:
        mov [palette], 0x320
        ret

;; Движение может быть вверх, вниз, вправо, влево, по диагонали в разных направлениях
check:
    cmp [command], 0
    je  .up
    cmp [command], 1
    je  .down
    cmp [command], 2
    je  .right
    cmp [command], 3
    je  .left
    cmp [command], 4
    je  .up_right
    cmp [command], 5
    je  .down_right
    cmp [command], 6
    je  .down_left
    cmp [command], 7
    je  .up_left
    ret                     ; неизвестная команда — ничего не делаем

    .up:
        dec qword [rand_y]
        cmp qword [rand_y], 0
        jge @f
        call color
        inc qword [rand_y]
        @@:
        ret

    .down:
        inc qword [rand_y]
        mov rax, [ymax]
        dec rax                  ; ymax-1 — последняя валидная строка
        cmp qword [rand_y], rax
        jle @f
        call color
        dec qword [rand_y]
        @@:
        ret

    .right:
        inc qword [rand_x]
        mov rax, [xmax]
        dec rax
        cmp qword [rand_x], rax
        jle @f
        call color
        dec qword [rand_x]
        @@:
        ret

    .left:
        dec qword [rand_x]
        cmp qword [rand_x], 0
        jge @f
        call color
        inc qword [rand_x]
        @@:
        ret

    .up_right:
	xor r12, r12
        dec qword [rand_y]
        cmp qword [rand_y], 0
        jge @f
        call color
	inc r12 ; Чтобы мы знали, что уже перекрасили
        inc qword [rand_y]
        @@:
        inc qword [rand_x]
        mov rax, [xmax]
        dec rax
        cmp qword [rand_x], rax
        jle @f
	test r12, r12 ; Повторно не красить
	dec qword [rand_x]
        jnz @f
        call color
        @@:
        ret

    .down_right:
	xor r12, r12
        inc qword [rand_y]
        mov rax, [ymax]
        dec rax
        cmp qword [rand_y], rax
        jle @f
	inc r12
        call color
        dec qword [rand_y]
        @@:
        inc qword [rand_x]
        mov rax, [xmax]
        dec rax
        cmp qword [rand_x], rax
        jle @f
	dec qword [rand_x]
	test r12, r12
	jnz @f
        call color
        @@:
        ret

    .down_left:
	xor r12, r12
        inc qword [rand_y]
        mov rax, [ymax]
        dec rax
        cmp qword [rand_y], rax
        jle @f
	inc r12
        call color
        dec qword [rand_y]
        @@:
        dec qword [rand_x]
        cmp qword [rand_x], 0
        jge @f
	inc qword [rand_x]
	test r12, r12
	jnz @f
        call color
        @@:
        ret

    .up_left:
	xor r12, r12
        dec qword [rand_y]
        cmp qword [rand_y], 0
        jge @f
        call color
	inc r12
        inc qword [rand_y]
        @@:
        dec qword [rand_x]
        cmp qword [rand_x], 0
        jge @f
	inc qword [rand_x]
	test r12, r12
	jnz @f
        call color
        @@:
        ret
     

;;Выбираем случайную цифру
get_digit:
	push rcx
	push rdx
	call get_random
	mov rcx, 10
	xor rdx, rdx
	div rcx
	xor rax,rax
	mov al, [digit + rdx]
	pop rdx
	pop rcx
	ret
