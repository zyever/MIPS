# ================================================================
#  选题 14：快速排序（难度 3） —— Weihai MIPS 汇编
# ================================================================
#  功能流程：
#    1) 拨码(SW7~SW0)拨入一个 8 位补码，按“中”键确认存入数组，n++
#       拨码状态同时实时显示在 8 盏小灯上
#    2) 按“上”键结束输入，开始快速排序（从小到大）
#    3) 按“右”键依次显示下一个结果，按“左”键回看上一个
#       十进制显示，负数前有“-”，正数前无符号
#
#  寄存器规划：
#    $s0 = n（元素个数）        $s1 = 显示下标 index
#    $s7 = 数组基址（0x1000）   $sp = 栈顶（0x2000，向下生长）
#    quicksort 形参：$a0 = lo，$a1 = hi；内部用 $s0/$s1/$s2 作局部量
#
#  地址约定（低 16 位统一编址；offset 当作无符号地址使用）：
#    数组      0x1000~0x103f（最多 16 个元素 = 64 字节）
#    显示缓冲  0x1040 符号码 / 0x1044 百位 / 0x1048 十位 / 0x104c 个位
#    I/O       0xfffe 拨码低 8 位(读)  0xfffb 按键(读)  0xfff9 LED(写)
#    数码管    由第 3 步的硬件模块扫描“显示缓冲”，数字编码：
#              0~9 数字、10 负号“-”、11 熄灭（正数无符号）
#
#  两个重要约定（第 2/3 步按此实现硬件）：
#    * 本课程处理器“只有 jal 有延迟槽”，需在 jal 后跟一条 NOP；
#      beq/bne/j/jr 均无延迟槽，后面不要加 NOP。
#    * 软件按“按下=1”处理按键；EGO2 按键硬件为低有效，
#      需在第 3 步的 I/O 模块里取反后再交给 CPU。
# ================================================================

        # ---------------- 入口与初始化 ----------------
main:
        addi $s7, $zero, 0x1000   # $s7 = 数组基址
        addi $sp, $zero, 0x2000   # $sp = 栈顶（向下生长）
        xor  $s0, $s0, $s0        # n = 0

        # 数组清零（16 个元素，避免未初始化读数）
        xor  $t0, $t0, $t0        # i = 0
zero_loop:
        slti $t2, $t0, 16         # i < 16 ?
        beq  $t2, $zero, zero_done
        sll  $t3, $t0, 2          # i*4
        add  $t3, $t3, $s7        # &a[i]
        sw   $zero, 0($t3)        # a[i] = 0
        addi $t0, $t0, 1
        j    zero_loop
zero_done:

# ---------------- 输入循环：拨码输入 n 个数 ----------------
input_loop:
        lbu  $t0, 0xfffe($zero)   # $t0 = 拨码低 8 位
        sb   $t0, 0xfff9($zero)   # 小灯实时显示拨码状态
        lbu  $t1, 0xfffb($zero)   # $t1 = 按键状态

        andi $t2, $t1, 0x01       # 中键 = bit0
        beq  $t2, $zero, chk_up   # 未按中键则检查上键

        # 中键按下：等待松开（消抖），再存入 a[n]
wait_mid:
        lbu  $t5, 0xfffb($zero)
        andi $t6, $t5, 0x01
        bne  $t6, $zero, wait_mid # 仍按下则继续等
        lbu  $t0, 0xfffe($zero)   # 松开后再读一次拨码（此时已稳定）
        sll  $t3, $t0, 24         # 8 位补码符号扩展到 32 位
        sra  $t3, $t3, 24
        sll  $t4, $s0, 2          # n*4
        add  $t4, $t4, $s7        # &a[n]
        sw   $t3, 0($t4)          # a[n] = 符号扩展后的值
        addi $s0, $s0, 1          # n++

chk_up:
        andi $t2, $t1, 0x02       # 上键 = bit1
        beq  $t2, $zero, input_loop

        # 上键按下：等待松开，然后开始排序
wait_up:
        lbu  $t5, 0xfffb($zero)
        andi $t6, $t5, 0x02
        bne  $t6, $zero, wait_up

# ---------------- 排序 ----------------
do_sort:
        slti $t0, $s0, 2          # n < 2 ?
        bne  $t0, $zero, show_init# n<=1 已有序，直接去显示
        xor  $a0, $a0, $a0        # lo = 0
        addi $a1, $s0, -1         # hi = n - 1
        jal  quicksort
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）
        j    show_init

# ================================================================
#  快速排序 quicksort(lo, hi)   形参 $a0=lo, $a1=hi
#  划分(Lomuto)内联在本函数内；$s0=lo, $s1=hi, $s2=p
# ================================================================
quicksort:
        addi $sp, $sp, -16
        sw   $ra, 12($sp)
        sw   $s0,  8($sp)
        sw   $s1,  4($sp)
        sw   $s2,  0($sp)

        add  $s0, $a0, $zero      # $s0 = lo
        add  $s1, $a1, $zero      # $s1 = hi

        slt  $t0, $s0, $s1        # lo < hi ?
        beq  $t0, $zero, qret     # 否则直接返回

        # ---- 划分开始：pivot = a[hi]，i = lo-1，j = lo ----
        sll  $t0, $s1, 2
        add  $t0, $t0, $s7
        lw   $t1, 0($t0)          # $t1 = pivot = a[hi]
        addi $t2, $s0, -1         # $t2 = i = lo-1
        add  $t3, $s0, $zero      # $t3 = j = lo

part_loop:
        slt  $t0, $t3, $s1        # j < hi ?
        beq  $t0, $zero, part_done

        sll  $t0, $t3, 2
        add  $t0, $t0, $s7
        lw   $t4, 0($t0)          # $t4 = a[j]
        slt  $t0, $t1, $t4        # pivot < a[j] ?（带符号比较）
        bne  $t0, $zero, no_swap  # 若 a[j] > pivot，跳过

        addi $t2, $t2, 1          # i++
        sll  $t0, $t2, 2
        add  $t0, $t0, $s7        # &a[i]
        lw   $t5, 0($t0)          # $t5 = a[i]
        sll  $t6, $t3, 2
        add  $t6, $t6, $s7        # &a[j]
        lw   $t7, 0($t6)          # $t7 = a[j]
        sw   $t7, 0($t0)          # a[i] = a[j]
        sw   $t5, 0($t6)          # a[j] = 旧 a[i]

no_swap:
        addi $t3, $t3, 1          # j++
        j    part_loop

part_done:
        addi $t2, $t2, 1          # p = i + 1
        add  $s2, $t2, $zero      # $s2 = p
        # 交换 a[p] 与 a[hi]
        sll  $t0, $s2, 2
        add  $t0, $t0, $s7        # &a[p]
        lw   $t4, 0($t0)
        sll  $t6, $s1, 2
        add  $t6, $t6, $s7        # &a[hi]
        lw   $t7, 0($t6)
        sw   $t7, 0($t0)          # a[p] = a[hi]
        sw   $t4, 0($t6)          # a[hi] = 旧 a[p]

        # 左递归 quicksort(lo, p-1)
        add  $a0, $s0, $zero
        addi $a1, $s2, -1
        jal  quicksort
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）

        # 右递归 quicksort(p+1, hi)
        addi $a0, $s2, 1
        add  $a1, $s1, $zero
        jal  quicksort
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）

qret:
        lw   $s2,  0($sp)
        lw   $s1,  4($sp)
        lw   $s0,  8($sp)
        lw   $ra, 12($sp)
        addi $sp, $sp, 16
        jr   $ra

# ---------------- 显示循环 ----------------
show_init:
        xor  $s1, $s1, $s1        # index = 0
show_loop:
        sll  $t0, $s1, 2
        add  $t0, $t0, $s7
        lw   $a0, 0($t0)          # $a0 = a[index]
        jal  show
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）

        lbu  $t1, 0xfffb($zero)   # 读按键

        andi $t2, $t1, 0x10       # 右键 = bit4
        beq  $t2, $zero, chk_left
wait_right:
        lbu  $t3, 0xfffb($zero)
        andi $t4, $t3, 0x10
        bne  $t4, $zero, wait_right
        addi $s1, $s1, 1          # index++
        slt  $t0, $s1, $s0        # index < n ?
        bne  $t0, $zero, show_loop
        xor  $s1, $s1, $s1        # 越界回绕到 0
        j    show_loop

chk_left:
        andi $t2, $t1, 0x08       # 左键 = bit3
        beq  $t2, $zero, show_loop
wait_left:
        lbu  $t3, 0xfffb($zero)
        andi $t4, $t3, 0x08
        bne  $t4, $zero, wait_left
        addi $s1, $s1, -1         # index--
        slt  $t0, $s1, $zero      # index < 0 ?
        beq  $t0, $zero, show_loop
        addi $s1, $s0, -1         # 越界回绕到 n-1
        j    show_loop

# ================================================================
#  show($a0 = 有符号数)：转十进制（符号 + 百/十/个位），写显示缓冲
#  叶子函数，只用 $t 寄存器；数字编码 0~9 数字、10='-'、11=熄灭
# ================================================================
show:
        slt  $t4, $a0, $zero      # 负数？
        beq  $t4, $zero, pos
        sub  $t0, $zero, $a0      # $t0 = 绝对值
        addi $t7, $zero, 10       # 符号码 = '-'
        j    conv
pos:
        add  $t0, $a0, $zero      # $t0 = 绝对值
        addi $t7, $zero, 11       # 符号码 = 熄灭（正数无符号）

conv:
        xor  $t1, $t1, $t1        # 百位 = 0
h_loop:
        slti $t5, $t0, 100        # 反复减 100（无除法指令）
        bne  $t5, $zero, h_done
        addi $t0, $t0, -100
        addi $t1, $t1, 1
        j    h_loop
h_done:
        xor  $t2, $t2, $t2        # 十位 = 0
t_loop:
        slti $t5, $t0, 10         # 反复减 10
        bne  $t5, $zero, t_done
        addi $t0, $t0, -10
        addi $t2, $t2, 1
        j    t_loop
t_done:
        # 此时 $t1=百位 $t2=十位 $t0=个位 $t7=符号码
        sw   $t7, 0x1040($zero)   # 写符号码到显示缓冲
        sw   $t1, 0x1044($zero)   # 写百位
        sw   $t2, 0x1048($zero)   # 写十位
        sw   $t0, 0x104c($zero)   # 写个位
        jr   $ra
