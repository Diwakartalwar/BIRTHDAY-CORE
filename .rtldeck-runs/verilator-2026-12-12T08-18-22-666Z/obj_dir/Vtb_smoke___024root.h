// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vtb_smoke.h for the primary calling header

#ifndef VERILATED_VTB_SMOKE___024ROOT_H_
#define VERILATED_VTB_SMOKE___024ROOT_H_  // guard

#include "verilated.h"
#include "verilated_timing.h"
class Vtb_smoke_std;
class Vtb_smoke_std__03a__03aprocess__Vclpkg;
class Vtb_smoke_std__03a__03asemaphore__Vclpkg;


class Vtb_smoke__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vtb_smoke___024root final {
  public:
    // CELLS
    Vtb_smoke_std* __PVT__std;
    Vtb_smoke_std__03a__03asemaphore__Vclpkg* std__03a__03asemaphore__Vclpkg;
    Vtb_smoke_std__03a__03aprocess__Vclpkg* std__03a__03aprocess__Vclpkg;

    // DESIGN SPECIFIC STATE
    // Anonymous structures to workaround compiler member-count bugs
    struct {
        CData/*0:0*/ tb_smoke__DOT__clk;
        CData/*0:0*/ tb_smoke__DOT__rst_n;
        CData/*0:0*/ tb_smoke__DOT__imem_resp_valid;
        CData/*0:0*/ tb_smoke__DOT__dmem_resp_valid;
        CData/*0:0*/ tb_smoke__DOT__trap;
        CData/*0:0*/ tb_smoke__DOT__imem_pending;
        CData/*0:0*/ tb_smoke__DOT__dmem_pending;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__imem_req_valid;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__imem_req_ready;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__dmem_req_valid;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__dmem_req_ready;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__ic_resp_valid;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__dc_resp_valid;
        CData/*2:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__state;
        CData/*3:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q;
        CData/*7:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q;
        CData/*2:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__state;
        CData/*3:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q;
        CData/*7:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q;
        CData/*2:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__state;
        CData/*3:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q;
        CData/*4:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q;
        CData/*2:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q;
        CData/*1:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__branch_taken;
        CData/*0:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal;
        CData/*0:0*/ __Vdly__tb_smoke__DOT__imem_resp_valid;
        CData/*0:0*/ __VdlyMask__tb_smoke__DOT__imem_resp_valid;
        CData/*0:0*/ __Vdly__tb_smoke__DOT__dmem_resp_valid;
        CData/*0:0*/ __VdlyMask__tb_smoke__DOT__dmem_resp_valid;
        CData/*0:0*/ __Vdly__tb_smoke__DOT__imem_pending;
        CData/*0:0*/ __VdlyMask__tb_smoke__DOT__imem_pending;
        CData/*0:0*/ __Vdly__tb_smoke__DOT__dmem_pending;
        CData/*0:0*/ __VdlyMask__tb_smoke__DOT__dmem_pending;
        CData/*0:0*/ __Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid;
        CData/*2:0*/ __Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state;
        CData/*2:0*/ __Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state;
        CData/*2:0*/ __Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v0;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7;
        CData/*0:0*/ __VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v8;
        CData/*0:0*/ __VstlFirstIteration;
        CData/*0:0*/ __VstlPhaseResult;
        CData/*0:0*/ __Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0;
        CData/*0:0*/ __Vtrigprevexpr___TOP__tb_smoke__DOT__rst_n__0;
        CData/*0:0*/ __VactPhaseResult;
        CData/*0:0*/ __VinactPhaseResult;
        CData/*0:0*/ __VnbaPhaseResult;
        IData/*31:0*/ tb_smoke__DOT__imem_resp_rdata;
        IData/*31:0*/ tb_smoke__DOT__dmem_resp_rdata;
        IData/*31:0*/ tb_smoke__DOT__imem_pending_addr;
    };
    struct {
        IData/*31:0*/ tb_smoke__DOT__dmem_pending_addr;
        IData/*31:0*/ tb_smoke__DOT__j;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__ic_resp_rdata;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__dc_resp_rdata;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q;
        IData/*21:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__i;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_dcache__DOT__k;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q;
        IData/*21:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__i;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_icache__DOT__k;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__pc;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__instr;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__rs1;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__rs2;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__imm;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted;
        IData/*31:0*/ tb_smoke__DOT__dut__DOT__u_core__DOT__n;
        IData/*31:0*/ __Vdly__tb_smoke__DOT__imem_resp_rdata;
        IData/*31:0*/ __Vdly__tb_smoke__DOT__dmem_resp_rdata;
        IData/*31:0*/ __Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata;
        IData/*31:0*/ __Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc;
        IData/*31:0*/ __VactIterCount;
        IData/*31:0*/ __VinactIterCount;
        IData/*31:0*/ __Vi;
        VlUnpacked<IData/*31:0*/, 256> tb_smoke__DOT__mem;
        VlUnpacked<IData/*31:0*/, 256> tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array;
        VlUnpacked<IData/*21:0*/, 256> tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array;
        VlUnpacked<CData/*0:0*/, 256> tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array;
        VlUnpacked<IData/*31:0*/, 256> tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array;
        VlUnpacked<IData/*21:0*/, 256> tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array;
        VlUnpacked<CData/*0:0*/, 256> tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array;
        VlUnpacked<IData/*31:0*/, 32> tb_smoke__DOT__dut__DOT__u_core__DOT__regs;
        VlUnpacked<QData/*63:0*/, 1> __VstlTriggered;
        VlUnpacked<QData/*63:0*/, 1> __VactTriggered;
        VlUnpacked<QData/*63:0*/, 1> __VactTriggeredAcc;
        VlUnpacked<QData/*63:0*/, 1> __VnbaTriggered;
        VlUnpacked<CData/*0:0*/, 2> __Vm_traceActivity;
    };
    VlNBACommitQueue<VlUnpacked<CData/*0:0*/, 256>, false, CData/*0:0*/, 1> __VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array;
    VlNBACommitQueue<VlUnpacked<CData/*0:0*/, 256>, false, CData/*0:0*/, 1> __VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array;
    VlDelayScheduler __VdlySched;
    VlTriggerScheduler __VtrigSched_he28a11dc__0;
    VlTriggerScheduler __VtrigSched_he28a119d__0;
    VlDynamicTriggerScheduler __VdynSched;

    // INTERNAL VARIABLES
    Vtb_smoke__Syms* vlSymsp;
    const char* vlNamep;

    // CONSTRUCTORS
    Vtb_smoke___024root(Vtb_smoke__Syms* symsp, const char* namep);
    ~Vtb_smoke___024root();
    VL_UNCOPYABLE(Vtb_smoke___024root);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
