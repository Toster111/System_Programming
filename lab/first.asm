	;; fork_exec_3.asm
	
	format elf64

	public _start

	extrn mydelay

	include "func.asm"

	section '.data' writable
	
	msg1 db "Enter the name of program", 0xa, 0
	msg2 db "The child process has terminated", 0xa, 0
	msg3 db "Enter the name of file if they exist", 0xa, 0		

	first db "lab_6", 0

	time dq 5000

	section '.bss' writable

	buffer rb 200
	in_buf   rb 200
	out_buf  rb 200

	status rd 1
	pid rq 1
	
	saved_envp rq 1
	argv_arr rq 4

section '.text' executable
	
_start:	
	mov rax, [rsp]
        lea rcx, [rsp + 8*rax + 16]
	mov [saved_envp], rcx

	.programm_lab_6:
		mov rsi, msg1
        	call print_str
        	call new_line 	

		mov rsi, buffer
		call input_keyboard

		cmp [buffer], 'q'
		jne @f
		call exit
		@@:

		mov rax, 57
		syscall
		cmp rax, 0
		jne .wwait

		mov rax, buffer
		mov [argv_arr], rax

		mov rsi, msg3
		call print_str

		mov rsi, in_buf
		call input_keyboard

		mov rax, in_buf
		mov [argv_arr + 8], rax

		mov rsi, msg3
                call print_str

                mov rsi, out_buf
                call input_keyboard
		
		mov rax, out_buf
                mov [argv_arr + 16], rax

		mov qword [argv_arr + 24], 0	
	
		mov rdi, buffer
		mov rsi, argv_arr
		mov rdx, [saved_envp]
		mov rax, 59
		syscall

		call exit

.wwait:
        mov [pid], rax

        .mm:
                mov rdi, [pid]
                mov rsi, status
                mov rdx, 1
                mov r10, 0
                mov rax, 61
                syscall

                call sleep

                cmp rax, 0
                jg .done

                cmp rax, 0
                je .mm

        .done:
                mov rsi, buffer
                xor rax, rax
                mov eax, [status]
                call number_str
                call print_str
                call new_line

                mov rsi, msg2
                call print_str

		jmp .programm

sleep:
	push rax
	push rdi
	mov rdi, [time]
	
	call mydelay

	pop rdi
	pop rax
	ret
