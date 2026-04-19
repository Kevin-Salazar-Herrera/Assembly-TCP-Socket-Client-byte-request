section .data
    random_data_header db "----- BEGINNING OF RANDOM DATA -----", 10
    sorted_data_header db "----- BEGINNING OF SORTED DATA -----", 10
    filename           db "output.txt", 0

    ; sockaddr_in struct for localhost:8080
    sockaddr:
        dw 2                  ; AF_INET
        dw 0x901F             ; Port 8080 in big endian
        dd 0x0100007F         ; IP 127.0.0.1
        dq 0, 0               ; Padding (16 bytes total)

section .bss
    sockfd           resq 1
    bytes_requested  resq 1
    buffer           resb 0x5FF

    hex_buf          resb 4     ; 3 chars + null

section .text
    global _start

_start:
    ; Create socket
    mov rax, 41
    mov rdi, 2
    mov rsi, 1
    xor rdx, rdx
    syscall
    mov [sockfd], rax

    ; Connect to server
    mov rax, 42
    mov rdi, [sockfd]
    lea rsi, [rel sockaddr]
    mov rdx, 16
    syscall

    ; Generate random request size: 0x100–0x5FF
    sub rsp, 2
    mov rax, 318             ; SYS_getrandom
    mov rdi, rsp
    mov rsi, 2
    xor rdx, rdx
    syscall
    movzx eax, word [rsp]
    and eax, 0x3FF           ; mask to 10 bits
    add eax, 0x100           ; range: 0x100–0x5FF
    mov [bytes_requested], rax
    add rsp, 2

    ; Convert to 3-digit hex
    mov ecx, eax             ; ECX = value
    lea edi, [rel hex_buf]
    call int_to_hex

    ; Send request
    mov rax, 44
    mov rdi, [sockfd]
    lea rsi, [rel hex_buf]
    mov rdx, 3
    xor r10, r10
    syscall

    ; Flush server message
    mov rax, 0
    mov rdi, [sockfd]
    lea rsi, [rel buffer]
    mov rdx, 128
    syscall

    ; Receive random bytes
    mov rax, 45
    mov rdi, [sockfd]
    lea rsi, [rel buffer]
    mov rdx, [bytes_requested]
    xor r10, r10
    syscall

    ; Save to file
    call write_random_data_to_file

    ; Sort the data
    lea rsi, [rel buffer]
    mov rcx, [bytes_requested]
    call selection_sort

    ; Write sorted data
    call write_sorted_data_to_file

    ; Exit
    mov rax, 60
    xor rdi, rdi
    syscall

; ============================
; Convert int in ECX to 3-digit hex string in [EDI]
; ============================
int_to_hex:
    mov ebx, ecx
    mov ecx, 3
.next:
    dec ecx
    mov eax, ebx
    shr eax, cl
    and eax, 0xF
    cmp al, 9
    jbe .digit
    add al, 'A' - 10
    jmp .store
.digit:
    add al, '0' 
.store:
    mov [edi + ecx], al
    test ecx, ecx
    jnz .next
    ret

; ============================
; Write random data to file
; ============================
write_random_data_to_file:
    mov rax, 2
    lea rdi, [rel filename]
    mov rsi, 577             ; O_CREAT | O_WRONLY
    mov rdx, 0666o
    syscall
    mov rbx, rax

    mov rax, 1
    mov rdi, rbx
    lea rsi, [rel random_data_header]
    mov rdx, 37
    syscall

    mov rax, 1
    mov rdi, rbx
    lea rsi, [rel buffer]
    mov rdx, [bytes_requested]
    syscall

    mov rax, 3
    mov rdi, rbx
    syscall
    ret

; ============================
; Write sorted data to file
; ============================
write_sorted_data_to_file:
    mov rax, 2
    lea rdi, [rel filename]
    mov rsi, 1025            ; O_APPEND | O_WRONLY
    mov rdx, 0666o
    syscall
    mov rbx, rax

    mov rax, 1
    mov rdi, rbx
    lea rsi, [rel sorted_data_header]
    mov rdx, 37
    syscall

    mov rax, 1
    mov rdi, rbx
    lea rsi, [rel buffer]
    mov rdx, [bytes_requested]
    syscall

    mov rax, 3
    mov rdi, rbx
    syscall
    ret

; ============================
; Selection sort
; RDI = buffer pointer, RCX = size
; ============================
selection_sort:
    push rbp
    mov rbp, rsp
    xor r8, r8
.outer:
    mov r9, r8
    mov r10, r8
    inc r10
.inner:
    cmp r10, rcx
    jge .swap
    movzx r11, byte [rsi + r10]
    movzx r12, byte [rsi + r9]
    cmp r11, r12
    jae .no_update
    mov r9, r10
.no_update:
    inc r10
    jmp .inner
.swap:
    cmp r9, r8
    je .continue
    mov al, [rsi + r8]
    mov bl, [rsi + r9]
    mov [rsi + r8], bl
    mov [rsi + r9], al
.continue:
    inc r8
    cmp r8, rcx
    jl .outer
    pop rbp
    ret

