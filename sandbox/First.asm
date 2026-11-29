format ELF64

public _start

include 'func.asm'

section '.data' writeable
    usage   db 'Usage: ./pyth a b', 0   ; сообщение при неверном числе аргументов
    cnt_msg db 'Count: ', 0             ; подпись перед общим количеством троек
    sp_str  db ' ', 0                   ; пробел между числами в строке "x y z"

section '.bss' writeable
    numbuf  rb 24                       ; буфер для number_str: число в виде строки
    a_val   rq 1                        ; параметр a (верхняя граница x)
    b_val   rq 1                        ; параметр b (верхняя граница y)

section '.text' executable

_start:
    pop rax
    cmp rax, 3          ; argc >= 3
    jl  .usage

    mov rsi, [rsp+8]           ; argv[1] -> a
    call str_number
    mov [a_val], rax
    mov rsi, [rsp+16]           ; argv[2] -> b
    call str_number
    mov [b_val], rax

    xor r15, r15                ; счётчик троек
    mov r12, 1                  ; x = 1
.xloop:
    cmp r12, [a_val]
    jg  .done
    mov r13, r12                ; y = x
    mov rbx, r12                ; z стартует с x (z только растёт при росте y)
.yloop:
    cmp r13, [b_val]
    jg  .xnext

    mov r14, r12
    imul r14, r14
    mov rax, r13
    imul rax, rax
    add r14, rax                ; r14 = x^2 + y^2
.sq:
    mov rax, rbx
    imul rax, rax
    cmp rax, r14
    jge .chk
    inc rbx
    jmp .sq
.chk:
    jne .ynext                  ; x^2+y^2 не полный квадрат

    mov rdi, r12
    mov rsi, r13
    call gcd
    mov rdi, rax
    mov rsi, rbx
    call gcd                    ; НОД(x, y, z)
    cmp rax, 1
    jne .ynext

    inc r15                     ; нашли тройку, печатаем "x y z"

    mov rax, r12
    mov rsi, numbuf
    call number_str
    call print_str
    mov rsi, sp_str
    call print_str

    mov rax, r13
    mov rsi, numbuf
    call number_str
    call print_str
    mov rsi, sp_str
    call print_str

    mov rax, rbx
    mov rsi, numbuf
    call number_str
    call print_str
    call new_line
.ynext:
    inc r13
    jmp .yloop
.xnext:
    inc r12
    jmp .xloop

.done:
    mov rsi, cnt_msg
    call print_str
    mov rax, r15
    mov rsi, numbuf
    call number_str
    call print_str
    call new_line
    call exit

.usage:
    mov rsi, usage
    call print_str
    call new_line
    call exit

; НОД(rdi, rsi) -> rax
gcd:
.l: test rsi, rsi
    jz  .r
    xor rdx, rdx
    mov rax, rdi
    div rsi
    mov rdi, rsi
    mov rsi, rdx
    jmp .l
.r: mov rax, rdi
    ret

