; second.asm - Программа с fork и вычислениями над массивом случайных чисел
format elf64
public _start
include 'func.asm'

section '.bss' writable
    buffer_begin    rq 1
    buffer_end      rq 1
    sort_buf        rq 1
    len_array       rq 1
    number          rq 1
    place           rb 100
    input_buf       rb 100
    selected_actions rb 20
    selected_count  rq 1
    child_pid       rq 1
    status          rq 1
    result_value    rq 1
    digit_count_buf rb 10
    shared_mem      rq 1
    current_action  rb 1

section '.data' writable
    f db "/dev/urandom", 0
    
    msg_list db "Available actions:", 0xa
             db "1. Median (rounded to integer)", 0xa
             db "2. Mean (rounded to integer)", 0xa
             db "3. 0.75 quantile", 0xa
             db "4. Most frequent digit", 0xa, 0
    
    msg_enter db "Enter number or 'r': ", 0
    msg_done  db " finished", 0xa, 0
    msg_proc  db "Process ", 0
    msg_result db " result = ", 0
    msg_start db "Starting processes...", 0xa, 0
    msg_invalid db "Invalid input", 0xa, 0
    msg_no_actions db "No actions selected", 0xa, 0

section '.text' executable

_start:
    ; Получаем размер массива из аргументов командной строки
    pop rcx
    cmp rcx, 2
    jne default_size
    mov rsi, [rsp+8]
    call str_number
    test rax, rax
    jz default_size
    mov [len_array], rax
    jmp alloc_memory

default_size:
    mov qword [len_array], 629

alloc_memory:
    ; Выделяем память в куче через brk
    xor rdi, rdi
    mov rax, 12
    syscall
    mov [buffer_begin], rax
    
    mov rax, [len_array]
    shl rax, 4
    add rax, [buffer_begin]
    mov rdi, rax
    mov rax, 12
    syscall
    mov [buffer_end], rax
    
    ; Буфер сортировки после основного массива
    mov rax, [len_array]
    shl rax, 3
    add rax, [buffer_begin]
    mov [sort_buf], rax

    ; Выделяем общую память для результатов (4 результата + 4 флага = 64 байта)
    xor rdi, rdi
    mov rsi, 64
    mov rdx, 3          ; PROT_READ|PROT_WRITE
    mov r10, 0x21       ; MAP_SHARED|MAP_ANONYMOUS
    mov r8, -1
    xor r9, r9
    mov rax, 9          ; mmap
    syscall
    mov [shared_mem], rax
    
    ; Обнуляем общую память
    mov rcx, rax
    xor rbx, rbx
.zero_shared_loop:
    mov qword [rcx + rbx*8], 0
    inc rbx
    cmp rbx, 8
    jb .zero_shared_loop

    ; Заполняем массив случайными числами из /dev/urandom
    mov rdi, f
    xor rsi, rsi
    mov rax, 2          ; open
    syscall
    test rax, rax
    js error_exit
    mov r8, rax
    
    xor r12, r12
.fill_loop:
    cmp r12, [len_array]
    jge fill_done
    mov rax, 0          ; read
    mov rdi, r8
    mov rsi, number
    mov rdx, 8
    syscall
    mov rax, [number]
    mov r10, [buffer_begin]
    mov [r10 + r12*8], rax
    inc r12
    jmp .fill_loop

fill_done:
    mov rax, 3          ; close
    mov rdi, r8
    syscall

    ; Выводим список действий
    mov rsi, msg_list
    call print_str

    ; Цикл ввода номеров действий
.input_loop:
    mov rsi, msg_enter
    call print_str
    
    mov rsi, input_buf
    call input_keyboard
    
    xor rax, rax
    mov al, [input_buf]
    cmp al, 'r'
    je run_processes
    cmp al, 'R'
    je run_processes
    cmp al, 0xa
    je .input_loop
    cmp al, 0
    je .input_loop
    cmp al, '1'
    jl .input_loop
    cmp al, '4'
    jg .input_loop
    
    ; Сохраняем выбранное действие
    mov rcx, [selected_count]
    cmp rcx, 4
    jge .input_loop
    mov [selected_actions + rcx], al
    inc rcx
    mov [selected_count], rcx
    jmp .input_loop

run_processes:
    mov rcx, [selected_count]
    test rcx, rcx
    jz no_actions
    
    mov rsi, msg_start
    call print_str
    
    xor r12, r12
.fork_loop:
    cmp r12, [selected_count]
    jge wait_all
    
    ; Сохраняем номер действия
    movzx rax, byte [selected_actions + r12]
    mov [current_action], al
    
    ; fork
    mov rax, 57
    syscall
    cmp rax, 0
    je child_process
    mov [child_pid], rax
    inc r12
    jmp .fork_loop

child_process:
    movzx rax, byte [current_action]
    cmp al, '1'
    je do_median
    cmp al, '2'
    je do_mean
    cmp al, '3'
    je do_quantile
    cmp al, '4'
    je do_frequent
    jmp child_exit

do_median:
    call compute_median
    jmp print_and_exit

do_mean:
    call compute_mean
    jmp print_and_exit

do_quantile:
    call compute_quantile
    jmp print_and_exit

do_frequent:
    call compute_frequent_digit
    jmp print_and_exit

print_and_exit:
    mov [result_value], rax
    
    mov rsi, msg_proc
    call print_str
    movzx rax, byte [current_action]
    mov rsi, place
    call number_str
    call print_str
    mov rsi, msg_result
    call print_str
    mov rax, [result_value]
    mov rsi, place
    call number_str
    call print_str
    call new_line
    
    ; Записываем результат в общую память
    movzx rax, byte [current_action]
    sub al, '0'
    dec al
    movzx rbx, al
    mov rax, [result_value]
    mov rcx, [shared_mem]
    mov [rcx + rbx*8], rax
    
    ; Устанавливаем флаг готовности
    mov rax, 1
    mov [rcx + 32 + rbx*8], rax
    
child_exit:
    mov rax, 60
    xor rdi, rdi
    syscall

wait_all:
    xor r12, r12
.wait_loop:
    cmp r12, [selected_count]
    jge exit_prog
    
    mov rax, 61         ; wait4
    mov rdi, -1
    mov rsi, status
    xor rdx, rdx
    xor r10, r10
    syscall
    
    mov rsi, msg_proc
    call print_str
    mov rax, r12
    inc rax
    mov rsi, place
    call number_str
    call print_str
    mov rsi, msg_done
    call print_str
    inc r12
    jmp .wait_loop

no_actions:
    mov rsi, msg_no_actions
    call print_str

exit_prog:
    call exit

error_exit:
    mov rsi, msg_invalid
    call print_str
    call exit

; Вычисление медианы
compute_median:
    call sort_array
    mov rax, [len_array]
    test rax, 1
    jz median_even
    shr rax, 1
    mov rbx, [sort_buf]
    mov rax, [rbx + rax*8]
    ret
median_even:
    shr rax, 1
    mov rbx, [sort_buf]
    mov rcx, [rbx + rax*8]
    dec rax
    add rcx, [rbx + rax*8]
    shr rcx, 1
    mov rax, rcx
    ret

; Вычисление среднего арифметического
compute_mean:
    xor rax, rax
    xor rcx, rcx
.sum_loop:
    cmp rcx, [len_array]
    jge do_div
    mov r10, [buffer_begin]
    add rax, [r10 + rcx*8]
    inc rcx
    jmp .sum_loop
do_div:
    mov rbx, [len_array]
    mov rcx, rbx
    shr rcx, 1
    add rax, rcx
    xor rdx, rdx
    div rbx
    ret

; Вычисление 0.75 квантиля
compute_quantile:
    call sort_array
    mov rax, [len_array]
    mov rbx, 3
    mul rbx
    shr rax, 2
    mov rbx, [sort_buf]
    mov rax, [rbx + rax*8]
    ret

; Вычисление наиболее часто встречающейся цифры
compute_frequent_digit:
    mov rsi, place
    add rsi, 50
    xor rax, rax
    mov rcx, 10
.clear_counters:
    mov byte [rsi + rcx - 1], al
    dec rcx
    jnz .clear_counters
    
    xor r12, r12
.num_loop:
    cmp r12, [len_array]
    jge find_max
    mov r10, [buffer_begin]
    mov rax, [r10 + r12*8]
    test rax, rax
    jz zero_case
.digit_loop:
    test rax, rax
    jz next_num
    xor rdx, rdx
    mov rbx, 10
    div rbx
    mov rsi, place
    add rsi, 50
    inc byte [rsi + rdx]
    jmp .digit_loop
.zero_case:
    mov rsi, place
    add rsi, 50
    inc byte [rsi]
.next_num:
    inc r12
    jmp .num_loop

find_max:
    xor rax, rax
    xor rbx, rbx
    mov rcx, 10
.find_loop:
    mov rsi, place
    add rsi, 50
    movzx rdx, byte [rsi + rcx - 1]
    cmp rdx, rbx
    jle .skip
    mov rbx, rdx
    mov rax, rcx
    dec rax
.skip:
    dec rcx
    jnz .find_loop
    ret

; Сортировка выбором
sort_array:
    push rbx
    push rcx
    push rdx
    push rsi
    push rdi
    push r9
    push r10
    push r11
    push r12
    
    mov rcx, [len_array]
    xor r12, r12
.copy_loop:
    cmp r12, rcx
    jge sort_outer
    mov rax, [buffer_begin + r12*8]
    mov rbx, [sort_buf]
    mov [rbx + r12*8], rax
    inc r12
    jmp .copy_loop

sort_outer:
    mov rcx, [len_array]
    xor r12, r12
.outer_loop:
    cmp r12, rcx
    jge sort_done
    mov rbx, [sort_buf]
    mov rax, [rbx + r12*8]
    mov r9, r12
    mov r10, r12
    inc r10
.inner_loop:
    cmp r10, rcx
    jge do_swap
    mov r11, [rbx + r10*8]
    cmp r11, rax
    jge next_inner
    mov rax, r11
    mov r9, r10
.next_inner:
    inc r10
    jmp .inner_loop
.do_swap:
    cmp r9, r12
    je no_swap
    mov rbx, [sort_buf]
    mov r11, [rbx + r12*8]
    mov rax, [rbx + r9*8]
    mov [rbx + r12*8], rax
    mov [rbx + r9*8], r11
.no_swap:
    inc r12
    jmp .outer_loop
sort_done:
    pop r12
    pop r11
    pop r10
    pop r9
    pop rdi
    pop rsi
    pop rdx
    pop rcx
    pop rbx
    ret
