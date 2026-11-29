format ELF64

public _start

include 'func.asm'

section '.data' writeable
    usage   db 'Usage: ./bak directory', 0                          ; не передан аргумент
    err_msg db 'Error: cannot open directory or no files found', 0  ; ошибка открытия
                                                                    ; или нет файлов
    ok_msg  db 'Created: ', 0                                       ; подпись перед именем копии

section '.bss' writeable
    dirbuf  rb 8192             ; буфер getdents64: записи linux_dirent64 одна за другой (d_reclen по смещению 16, d_name по смещению 19)
    stbuf   rb 144              ; буфер для stat: struct stat на x86-64 занимает 144 байта (st_mode по смещению 24, st_size по смещению 48)
    path    rb 4352             ; текущий путь "каталог/имя"; в конце программы перестраивается в "…имя.bak"
    best    rb 4352             ; путь к самому большому из найденных файлов
    bestsz  rq 1                ; размер самого большого файла (-1, пока ничего не найдено)
    dirend  rq 1                ; адрес внутри path сразу после "каталог/": сюда дописывается имя очередного файла
    buf     rb 65536            ; буфер копирования: порция данных между read и write

section '.text' executable

_start:
    ; разбор аргументов командной строки
    pop rax                     ; rax = argc
    cmp rax, 2                  ; нужно 2: имя программы и каталог
    jl  .usage

    pop rsi
    pop r12                     ; r12 = argv[1], адрес строки с именем каталога

    ; path = "каталог/"
    mov rsi, r12                ; откуда копируем
    mov rdi, path               ; куда копируем
.cp:
    mov al, [rsi]               ; al = очередной символ имени
    inc rsi
    test al, al                 ; конец строки?
    jz  .cpd
    mov [rdi], al               ; записываем символ в path
    inc rdi
    jmp .cp
.cpd:
    mov byte [rdi], '/'         ; на месте нуля ставим '/'
    inc rdi
    mov [dirend], rdi           ; запоминаем: имена файлов дописываются отсюда

    ; открываем каталог
    mov rax, 2                  ; syscall open
    mov rdi, r12                ; имя каталога
    mov rsi, 0x10000            ; O_RDONLY | O_DIRECTORY
    xor rdx, rdx
    syscall
    test rax, rax
    js  .fail                   ; отрицательное значение: ошибка открытия
    mov r13, rax                ; r13 = дескриптор каталога
    mov qword [bestsz], -1      ; пока ни одного файла не нашли

    ;чтение каталога порциями
.gd:
    mov rax, 217                ; syscall getdents64
    mov rdi, r13                ; дескриптор каталога
    mov rsi, dirbuf             ; буфер для записей
    mov rdx, 8192               ; размер буфера
    syscall
    test rax, rax
    jle .gdone                  ; 0 - записей больше нет, <0 - ошибка
    mov r14, rax                ; r14 = сколько байт получено
    xor r15, r15                ; r15 = смещение первой записи = 0

    ; обход записей в буфере
.ent:
    cmp r15, r14
    jge .gd                     ; если дошли до конца порции, запрашиваем следующую
    mov rbx, dirbuf
    add rbx, r15                ; rbx = адрес текущей записи
    movzx rbp, word [rbx+16]    ; rbp = d_reclen (длина записи)
    lea rsi, [rbx+19]           ; rsi = d_name (имя файла, оканчивается нулём)
    mov rdi, [dirend]           ; rdi = место в path после "каталог/"
.nm:
    mov al, [rsi]               ; копируем имя в path вместе с завершающим 0
    inc rsi
    mov [rdi], al
    inc rdi
    test al, al
    jnz .nm                     ; path = "каталог/имя"

    ; узнаём тип и размер
    mov rax, 4                  ; syscall stat
    mov rdi, path
    mov rsi, stbuf
    syscall
    test rax, rax
    js  .next                   ; stat не удался: пропускаем запись
    mov eax, dword [stbuf+24]         ; eax = st_mode
    and eax, 0xF000             ; оставляем биты типа файла
    cmp eax, 0x8000             ; 0x8000 = обычный файл
    jne .next                   ; каталог, ссылка, устройство и пр.: пропускаем
    mov rax, qword [stbuf+48]         ; rax = st_size
    cmp rax, [bestsz]
    jle .next                   ; не больше найденного ранее: пропускаем
    mov [bestsz], rax           ; новый рекордсмен по размеру

    ; запоминаем его путь: best = path
    mov rsi, path
    mov rdi, best
.cb:
    mov al, [rsi]
    inc rsi
    mov [rdi], al
    inc rdi
    test al, al
    jnz .cb

.next:
    add r15, rbp                ; переходим к следующей записи
    jmp .ent

    ; обход закончен
.gdone:
    mov rax, 3
    mov rdi, r13                ; закрываем каталог
    syscall
    cmp qword [bestsz], -1
    je  .fail                   ; ни одного обычного файла в каталоге нет

    ; path = best + ".bak"
    mov rsi, best
    mov rdi, path
.c2:
    mov al, [rsi]               ; копируем путь вместе с нулём
    inc rsi
    mov [rdi], al
    inc rdi
    test al, al
    jnz .c2
    dec rdi                     ; rdi указывает на байт после нуля, возвращаемся на ноль
    mov dword [rdi], '.bak'     ; пишем 4 символа ".bak" поверх нуля
    mov byte [rdi+4], 0         ; новый завершающий 0

    ; открываем исходный файл и файл-копию
    mov rax, 2                  ; open(best, O_RDONLY)
    mov rdi, best
    xor rsi, rsi
    syscall
    test rax, rax
    js  .fail
    mov r12, rax                ; r12 = fd исходного файла

    mov rax, 2                  ; open(path, O_WRONLY|O_CREAT|O_TRUNC, 0644)
    mov rdi, path
    mov rsi, 0x241              ; 0x1 WRONLY | 0x40 CREAT | 0x200 TRUNC
    mov rdx, 420                ; права rw-r--r--
    syscall
    test rax, rax
    js  .fail
    mov r13, rax                ; r13 = fd файла-копии

    ; копирование
.rd:
    xor rax, rax                ; read
    mov rdi, r12
    mov rsi, buf
    mov rdx, 65536
    syscall
    test rax, rax
    jle .fin                    ; 0 - конец файла, <0 - ошибка чтения
    mov rdx, rax                ; пишем столько байт, сколько прочитали
    mov rax, 1                  ; syscall write
    mov rdi, r13
    mov rsi, buf
    syscall
    jmp .rd

.fin:
    mov rax, 3                  ; закрываем исходный файл
    mov rdi, r12
    syscall
    mov rax, 3                  ; закрываем файл-копию
    mov rdi, r13
    syscall

    ; сообщаем результат
    mov rsi, ok_msg
    call print_str              ; "Created: "
    mov rsi, path
    call print_str              ; путь созданной копии
    call new_line
    call exit

    ; обработка ошибок

.usage:
    mov rsi, usage
    call print_str
    call new_line
    call exit
.fail:
    mov rsi, err_msg
    call print_str
    call new_line
    call exit
