format elf64
	public _start
	include 'func.asm'

	stack_size = 8192

	section '.bss' writable

	n          rq 1		; параметр командной строки
	sum_plus   rq 1		; сумма прибавляемых элементов
	sum_minus  rq 1		; сумма вычитаемых элементов
	result     rq 1		; итоговая сумма
	pid1       rq 1
	pid2       rq 1
	buffer     rb 100

	section '.data' writable

	msg_error  db 'usage: clone_sum n',0xa,0
	minus_sign db '-',0

	section '.text' executable

_start:
	;; Считываем количество параметров командной строки
	pop rcx
	cmp rcx, 2
	jne error

	;; Преобразуем значение из командной строки в число
	mov rsi, [rsp+8]
	call str_number
	mov [n], rax

	;;Первый дочерний процесс
	call alloc_stack	; rax = вершина стека для потомка
	mov rsi, rax		; 2-й параметр clone: стек потомка
	mov rdi, 0x111		; CLONE_VM | SIGCHLD
	xor rdx, rdx
	xor r10, r10
	xor r8, r8
	mov rax, 56		; системный вызов clone
	syscall
	cmp rax, 0
	jl error
	je child_plus		; rax = 0 мы в потомке
	mov [pid1], rax

	;;Второй дочерний процесс
	call alloc_stack
	mov rsi, rax
	mov rdi, 0x111
	xor rdx, rdx
	xor r10, r10
	xor r8, r8
	mov rax, 56
	syscall
	cmp rax, 0
	jl error
	je child_minus
	mov [pid2], rax

	;;Родитель ждёт завершения обоих потомков
	mov rdi, [pid1]
	xor rsi, rsi
	xor rdx, rdx
	xor r10, r10
	mov rax, 61
	syscall

	mov rdi, [pid2]
	xor rsi, rsi
	xor rdx, rdx
	xor r10, r10
	mov rax, 61
	syscall

	;;Итоговая сумма = прибавляемые - вычитаемые
	mov rax, [sum_plus]
	sub rax, [sum_minus]
	mov [result], rax

	cmp rax, 0
	jge print_result
	mov rsi, minus_sign	; результат отрицательный: печатаем '-'
	call print_str
	mov rax, [result]
	neg rax

print_result:
	mov rsi, buffer
	call number_str
	call print_str
	call new_line
	call exit

;; Потомок 1: 1 + 3 + 5 + ... (нечётные элементы, прибавляются)
child_plus:
	xor rax, rax
	mov rcx, 1
.loop:
	cmp rcx, [n]
	jg .done
	add rax, rcx
	add rcx, 2
	jmp .loop
.done:
	mov [sum_plus], rax
	jmp child_exit

;; Потомок 2: 2 + 4 + 6 + ... (чётные элементы, вычитаются)
child_minus:
	xor rax, rax
	mov rcx, 2
.loop:
	cmp rcx, [n]
	jg .done
	add rax, rcx
	add rcx, 2
	jmp .loop
.done:
	mov [sum_minus], rax
	jmp child_exit

child_exit:
	xor rdi, rdi
	mov rax, 60		; exit только для потомка
	syscall

;; Анонимное отображение в память под стек потомка
;; output: rax = адрес вершины стека
alloc_stack:
	mov rdi, 0
	mov rsi, stack_size
	mov rdx, 0x3		; PROT_READ | PROT_WRITE
	mov r10, 0x22		; MAP_ANONYMOUS | MAP_PRIVATE
	mov r8, -1
	mov r9, 0
	mov rax, 9		; mmap
	syscall
	cmp rax, 0
	jl error
	add rax, stack_size
	ret

error:
	mov rsi, msg_error
	call print_str
	call exit
