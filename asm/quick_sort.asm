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
#  两个重要约定
#    * 本课程处理器“只有 jal 有延迟槽”，需在 jal 后跟一条 NOP；
#      beq/bne/j/jr 均无延迟槽，后面不要加 NOP。
/*
jal以及延迟槽的详细解释：
输入：
    当前 PC
    jal 机器码

动作：
    $31 ← PC + 8
    解析机器码中的 target
    拼接得到跳转目标地址
    执行延迟槽指令

最终：
    PC ← 跳转目标地址

在取出 jal 时，CPU 通常已经开始取下一条指令了。

如果跳转立即生效，那么刚刚取出的下一条指令可能需要被丢弃，造成流水线资源浪费。

经典 MIPS 采用延迟槽规则：
跳转指令后面的那条指令照常执行，再转移到目标地址。

这样可以利用已经进入流水线的指令，提高效率。

但是本课程实现的是多周期cpu，并没有流水线技术，也就是说执行jal时，下一条指令还没有取出来，并不能利用延迟槽，所以后边跟一个NOP操作（空操作），这样子就不会导致后边的指令因为延迟槽而没有被执行


（回到保存的返回地址是使用无条件跳转指令）
*/
#    * 软件按“按下=1”处理按键；EGO2 按键硬件为低有效，
#      需在接下来的的 I/O 模块里取反后再交给 CPU。
# ================================================================


        # ---------------- 入口与初始化 ----------------
main:
        addi $s7, $zero, 0x1000   # $s7 = 数组基址；C：int *a = (int *)0x1000;
        addi $sp, $zero, 0x2000   # $sp = 栈顶（向下生长）；C：
        xor  $s0, $s0, $s0        # n = 0；C：int n = 0;

        # 数组清零（16 个元素，避免未初始化读数）
        xor  $t0, $t0, $t0        # i = 0；C：int i = 0;
zero_loop:
        slti $t2, $t0, 16         #     slti 是将立即数带符号扩展后与寄存器里的数进行带符号比较   i < 16 ?；C：while (i < 16) {
        beq  $t2, $zero, zero_done # 不满足条件就退出循环；C：结束 while (i < 16)
        sll  $t3, $t0, 2          # i*4（int 占 4 字节）；C：    a[i] = 0;
        add  $t3, $t3, $s7        # &a[i]
        sw   $zero, 0($t3)        # a[i] = 0
        addi $t0, $t0, 1          # i++；C：    i++;
        j    zero_loop            # 回到循环条件；C：}
zero_done:











//这里的地址是码开关的内存映射 I/O 地址，不是普通 RAM。lbu $t0, 0xfffe($zero) 会让 CPU 从这个地址读一个字节；拨码当前的 8 位状态由硬件 I/O 模块提供给 CPU
//也就是说，通过这个方法就可以读取I/O的状态，保存I/O的状态




//注意这个n 他是元素的个数  但是当前元素的下标就是上一个状态下元素的个数  所以n可以当作是数组下标，在装数后n要加1
# ---------------- 输入循环：拨码输入 n 个数 ----------------
input_loop:
        lbu  $t0, 0xfffe($zero)   # $t0 = 拨码低 8 位；C：while (1) { unsigned char switches = *(volatile unsigned char *)0xfffe;
        sb   $t0, 0xfff9($zero)   # 小灯实时显示拨码状态；C：*(volatile unsigned char *)0xfff9 = switches;
        lbu  $t1, 0xfffb($zero)   # $t1 = 按键状态；C：unsigned char keys = *(volatile unsigned char *)0xfffb;

        andi $t2, $t1, 0x01       # 中键 = bit0；C：if (keys & 0x01) {
        beq  $t2, $zero, chk_up   # 未按中键则检查上键；C：} else goto chk_up;   
        # 中键按下：等待松开（消抖），再存入 a[n]
wait_mid:
        lbu  $t5, 0xfffb($zero)   # 重新读取按键；C：keys = *(volatile unsigned char *)0xfffb;
        andi $t6, $t5, 0x01       # 检查中键 bit0；C：if (keys & 0x01)
        bne  $t6, $zero, wait_mid # 仍按下则继续等；C：    continue;  // 等待松键
        lbu  $t0, 0xfffe($zero)   # 松开后再读一次拨码；C：switches = *(volatile unsigned char *)0xfffe;
        sll  $t3, $t0, 24         # 准备将 8 位补码符号扩展到 32 位
        sra  $t3, $t3, 24
                                  # 上两条合起来；C：int value = (switches & 0x80) ? switches - 256 : switches;
        sll  $t4, $s0, 2          # n*4（计算 a[n] 的字节偏移）
        add  $t4, $t4, $s7        # &a[n]
        sw   $t3, 0($t4)          # a[n] = 符号扩展后的值；C：a[n] = value;
        addi $s0, $s0, 1          # n++；C：n++;

chk_up:
        andi $t2, $t1, 0x02       # 上键 = bit1；C：if (!(keys & 0x02))
        beq  $t2, $zero, input_loop # 没按上键就继续输入；C：    continue; }

        # 上键按下：等待松开，然后开始排序
wait_up:
        lbu  $t5, 0xfffb($zero)   # 重新读取按键；C：keys = *(volatile unsigned char *)0xfffb;
        andi $t6, $t5, 0x02       # 检查上键 bit1；C：if (keys & 0x02)
        bne  $t6, $zero, wait_up  # 仍按下则继续等；C：    continue;

//这里的过程是，读取拨码状态——>显示到led灯-> 检测中键是否按下->没按下就检查上键（是否需要开始排序）->  等到中键按下->把数存到数组里边
//注意会检测中键和上键是否松开，松开才开始之后的步骤，未松开就继续检测状态，直到松开





# ---------------- 排序 ----------------
do_sort:
        slti $t0, $s0, 2          # n < 2 ?；C：if (n < 2) goto show_init;
        bne  $t0, $zero, show_init # n<=1 已有序，直接去显示
        xor  $a0, $a0, $a0        # lo = 0；C：quicksort(0, n - 1);
        addi $a1, $s0, -1         # hi = n - 1
        jal  quicksort            # 调用 quicksort(lo, hi)
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）；C：无对应语句，由调用约定处理
        j    show_init            # 排序完成后进入显示

# ================================================================
#  快速排序 quicksort(lo, hi)   形参 $a0=lo, $a1=hi
#  划分(Lomuto)内联在本函数内；$s0=lo, $s1=hi, $s2=p
# ================================================================
quicksort:
        addi $sp, $sp, -16        # 为本次递归调用分配栈帧；C：进入函数时由编译器建立栈帧  //栈向下生长
        sw   $ra, 12($sp)         # 保存返回地址；C：保存调用现场（编译器自动处理）
        sw   $s0,  8($sp)         # 保存外层的 $s0（这里主程序用它保存 n）
        sw   $s1,  4($sp)         # 保存外层的 $s1
        sw   $s2,  0($sp)         # 保存外层的 $s2

/*
第一次递归 quicksort(lo, p-1) 会改写它们，而回来做第二次 quicksort(p+1, hi) 还需要原来的 lo/hi —— 存 8($sp)、4($sp)
· $s2(p)：划分算出的 p，左右两次递归都要用 —— 存 0（$sp）  所以这里需要保存 lo，hi,p
*/


        add  $s0, $a0, $zero      # $s0 = lo；C：int lo = a0;
        add  $s1, $a1, $zero      # $s1 = hi；C：int hi = a1;

        slt  $t0, $s0, $s1        # lo < hi ?；C：if (lo >= hi) return;
        beq  $t0, $zero, qret     # 否则直接返回

        # ---- 划分开始：pivot = a[hi]，i = lo-1，j = lo ----
        sll  $t0, $s1, 2          # 计算 hi*4（int 元素的字节偏移）
        add  $t0, $t0, $s7        # 得到 &a[hi]
        lw   $t1, 0($t0)          # $t1 = pivot = a[hi]；C：int pivot = a[hi];
        addi $t2, $s0, -1         # $t2 = i = lo-1；C：int i = lo - 1;
        add  $t3, $s0, $zero      # $t3 = j = lo；C：int j = lo;

part_loop:
        slt  $t0, $t3, $s1        # j < hi ?；C：for (; j < hi; j++) {
        beq  $t0, $zero, part_done # j 到达 hi，结束扫描

        sll  $t0, $t3, 2          # 计算 j*4
        add  $t0, $t0, $s7        # 得到 &a[j]
        lw   $t4, 0($t0)          # $t4 = a[j]；C：int current = a[j];
        slt  $t0, $t1, $t4        # pivot < a[j] ?（带符号比较）；C：if (pivot < a[j])
        bne  $t0, $zero, no_swap  # 若 a[j] > pivot，跳过交换；C：    continue;

        addi $t2, $t2, 1          # i++；C：    i++;
        sll  $t0, $t2, 2          # 计算 i*4
        add  $t0, $t0, $s7        # 得到 &a[i]
        lw   $t5, 0($t0)          # $t5 = a[i]；C：    int temp = a[i];
        sll  $t6, $t3, 2          # 计算 j*4
        add  $t6, $t6, $s7        # 得到 &a[j]
        lw   $t7, 0($t6)          # $t7 = a[j]
        sw   $t7, 0($t0)          # a[i] = a[j]；C：    a[i] = a[j];
        sw   $t5, 0($t6)          # a[j] = 旧 a[i]；C：    a[j] = temp;

no_swap:
        addi $t3, $t3, 1          # j++；C：}
        j    part_loop            # 回到循环条件

part_done:
        addi $t2, $t2, 1          # p = i + 1；C：int p = i + 1;
        add  $s2, $t2, $zero      # $s2 = p
        # 交换 a[p] 与 a[hi]
        sll  $t0, $s2, 2          # 计算 p*4
        add  $t0, $t0, $s7        # 得到 &a[p]
        lw   $t4, 0($t0)          # 保存旧 a[p]；C：int temp = a[p];
        sll  $t6, $s1, 2          # 计算 hi*4
        add  $t6, $t6, $s7        # 得到 &a[hi]
        lw   $t7, 0($t6)          # 读取 a[hi]
        sw   $t7, 0($t0)          # a[p] = a[hi]；C：a[p] = a[hi];
        sw   $t4, 0($t6)          # a[hi] = 旧 a[p]；C：a[hi] = temp;

        # 左递归 quicksort(lo, p-1)
        add  $a0, $s0, $zero      # 第一个参数 lo；C：quicksort(lo, p - 1);
        addi $a1, $s2, -1         # 第二个参数 p-1
        jal  quicksort            # 递归排序基准左侧
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）；C：无对应语句

        # 右递归 quicksort(p+1, hi)
        addi $a0, $s2, 1          # 第一个参数 p+1；C：quicksort(p + 1, hi);
        add  $a1, $s1, $zero      # 第二个参数 hi
        jal  quicksort            # 递归排序基准右侧
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）；C：无对应语句

qret:
        lw   $s2,  0($sp)         # 恢复调用前的 $s2；C：函数返回时恢复调用现场（编译器自动处理）
        lw   $s1,  4($sp)         # 恢复调用前的 $s1
        lw   $s0,  8($sp)         # 恢复调用前的 $s0
        lw   $ra, 12($sp)         # 恢复返回地址
        addi $sp, $sp, 16         # 释放当前栈帧
        jr   $ra                  # 返回调用处；C：return;

//此处主要就是对栈帧以及递归的理解





# ---------------- 显示循环 ----------------
show_init:
        xor  $s1, $s1, $s1        # index = 0；C：int index = 0;
show_loop:
        sll  $t0, $s1, 2          # 计算 index*4；C：while (1) {
        add  $t0, $t0, $s7        # 得到 &a[index]
        lw   $a0, 0($t0)          # $a0 = a[index]；C：show(a[index]);
        jal  show                 # 调用显示函数
        sll  $zero, $zero, 0      # NOP（jal 延迟槽）；C：无对应语句

        lbu  $t1, 0xfffb($zero)   # 读按键；C：unsigned char keys = *(volatile unsigned char *)0xfffb;

        andi $t2, $t1, 0x10       # 右键 = bit4；C：if (keys & 0x10) {
        beq  $t2, $zero, chk_left # 没按右键就检查左键
wait_right:
        lbu  $t3, 0xfffb($zero)   # 重新读取按键；C：keys = *(volatile unsigned char *)0xfffb;
        andi $t4, $t3, 0x10       # 检查右键是否仍按下
        bne  $t4, $zero, wait_right # 仍按下就继续等待松开
        addi $s1, $s1, 1          # index++；C：    index++;
        slt  $t0, $s1, $s0        # index < n ?；C：    if (index >= n) index = 0;
        bne  $t0, $zero, show_loop # 未越界，回到循环显示下一项
        xor  $s1, $s1, $s1        # 越界回绕到 0
        j    show_loop            # 继续显示
                                  # C：}

chk_left:
        andi $t2, $t1, 0x08       # 左键 = bit3；C：if (keys & 0x08) {
        beq  $t2, $zero, show_loop # 没按左键，回去继续显示当前项
wait_left:
        lbu  $t3, 0xfffb($zero)   # 重新读取按键；C：keys = *(volatile unsigned char *)0xfffb;
        andi $t4, $t3, 0x08       # 检查左键是否仍按下
        bne  $t4, $zero, wait_left # 仍按下就继续等待松开
        addi $s1, $s1, -1         # index--；C：    index--;
        slt  $t0, $s1, $zero      # index < 0 ?；C：    if (index < 0) index = n - 1;
        beq  $t0, $zero, show_loop # 没越界，继续显示
        addi $s1, $s0, -1         # 越界回绕到 n-1
        j    show_loop            # 继续显示
                                  # C：}}

//显示的逻辑和加载数的逻辑差不多


# ================================================================
#  show($a0 = 有符号数)：转十进制（符号 + 百/十/个位），写显示缓冲
#  叶子函数，只用 $t 寄存器；数字编码 0~9 数字、10='-'、11=熄灭
# ================================================================
show:
        slt  $t4, $a0, $zero      # 负数？；C：int value = input, magnitude, signCode; if (value < 0) {
        beq  $t4, $zero, pos      # 非负数跳到 pos
        sub  $t0, $zero, $a0      # $t0 = 绝对值；C：    magnitude = -value;
        addi $t7, $zero, 10       # 符号码 = '-'；C：    signCode = 10;
        j    conv                 # 跳过正数处理
pos:
        add  $t0, $a0, $zero      # $t0 = 数值；C：} else { magnitude = value;
        addi $t7, $zero, 11       # 符号码 = 熄灭（正数无符号）；C：signCode = 11; }

conv:
        xor  $t1, $t1, $t1        # 百位 = 0；C：int hundreds = 0;
h_loop:
        slti $t5, $t0, 100        # 剩余值是否小于 100；C：while (magnitude >= 100) {
        bne  $t5, $zero, h_done   # 小于 100 就结束循环
        addi $t0, $t0, -100       # magnitude -= 100；C：    magnitude -= 100;
        addi $t1, $t1, 1          # hundreds++；C：    hundreds++;
        j    h_loop               # }
h_done:
        xor  $t2, $t2, $t2        # 十位 = 0；C：int tens = 0;
t_loop:
        slti $t5, $t0, 10         # 剩余值是否小于 10；C：while (magnitude >= 10) {
        bne  $t5, $zero, t_done   # 小于 10 就结束循环
        addi $t0, $t0, -10        # magnitude -= 10；C：    magnitude -= 10;
        addi $t2, $t2, 1          # tens++；C：    tens++;
        j    t_loop               # }
t_done:
        # 此时 $t1=百位 $t2=十位 $t0=个位 $t7=符号码
        sw   $t7, 0x1040($zero)   # 写符号码；C：*(volatile int *)0x1040 = signCode;
        sw   $t1, 0x1044($zero)   # 写百位；C：*(volatile int *)0x1044 = hundreds;
        sw   $t2, 0x1048($zero)   # 写十位；C：*(volatile int *)0x1048 = tens;
        sw   $t0, 0x104c($zero)   # 写个位；C：*(volatile int *)0x104c = magnitude;
        jr   $ra                  # 返回调用处；C：return;

输入是8位补码，所以显示百位十位个位就够了。