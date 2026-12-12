OUTPUT_ARCH( "riscv" )
ENTRY(_start)

SECTIONS
{
  . = 0x00000000;
  .text.init : { *(.text.init) }
  . = ALIGN(0x100);
  .tohost : { *(.tohost) }
  . = ALIGN(0x100);
  .text : { *(.text) *(.text.*) }
  . = ALIGN(0x100);
  .rodata : { *(.rodata) *(.rodata.*) }
  . = ALIGN(0x100);
  .data : { *(.data) *(.data.*) }
  . = ALIGN(0x100);
  .sdata : {
    __global_pointer$ = . + 0x800;
    *(.srodata.cst16) *(.srodata.cst8) *(.srodata.cst4) *(.srodata.cst2) *(.srodata*)
    *(.sdata .sdata.* .gnu.linkonce.s.*)
  }
  . = ALIGN(0x100);
  .sbss : {
    *(.sbss .sbss.* .gnu.linkonce.sb.*)
    *(.scommon)
  }
  . = ALIGN(0x100);
  .bss : { *(.bss) *(.bss.*) *(COMMON) }
  . = ALIGN(0x100);
  _tdata_begin = .;
  .tdata : { *(.tdata) *(.tdata.*) }
  _tdata_end = .;
  .tbss : { *(.tbss) *(.tbss.*) }
  _tbss_end = .;
  _end = .;
}
