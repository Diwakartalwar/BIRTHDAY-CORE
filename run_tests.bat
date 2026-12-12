@echo off
setlocal

python tools\asm.py --self-test
if errorlevel 1 exit /b 1

python tools\asm.py tb\prog_rv32i_a.s -o tb\prog_rv32i_a.hex
if errorlevel 1 exit /b 1

python tools\asm.py tb\prog_rv32i_b.s -o tb\prog_rv32i_b.hex
if errorlevel 1 exit /b 1

python tools\asm.py tb\prog_irq.s -o tb\prog_irq.hex
if errorlevel 1 exit /b 1

python tools\asm.py tb\prog_m.s -o tb\prog_m.hex
if errorlevel 1 exit /b 1

python tools\asm.py tb\prog_bus.s -o tb\prog_bus.hex
if errorlevel 1 exit /b 1

python tools\asm.py tb\prog_csr.s -o tb\prog_csr.hex
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_smoke -o "%TEMP%\simv_smoke.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_smoke.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_smoke.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_traps -o "%TEMP%\simv_traps.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_traps.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_traps.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_rv32i_a -o "%TEMP%\simv_rv32i_a.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_rv32i_a.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_rv32i_a.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_rv32i_b -o "%TEMP%\simv_rv32i_b.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_rv32i_b.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_rv32i_b.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_irq -o "%TEMP%\simv_irq.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_irq.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_irq.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_m -o "%TEMP%\simv_m.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_m.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_m.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_bus -o "%TEMP%\simv_bus.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_bus.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_bus.out"
if errorlevel 1 exit /b 1

iverilog -g2012 -Wall -s tb_csr -o "%TEMP%\simv_csr.out" rtl\direct_mapped_cache.sv rtl\birthday_muldiv.sv rtl\birthday_core.sv rtl\birthday_soc.sv tb\rv32i_cov.sv tb\tb_csr.sv
if errorlevel 1 exit /b 1
vvp "%TEMP%\simv_csr.out"
if errorlevel 1 exit /b 1

echo ALL TESTS PASSED
