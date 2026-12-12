// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_smoke.h for the primary calling header

#include "Vtb_smoke__pch.h"

VlCoroutine Vtb_smoke___024root___eval_initial__TOP__Vtiming__0(Vtb_smoke___024root* vlSelf);
VlCoroutine Vtb_smoke___024root___eval_initial__TOP__Vtiming__1(Vtb_smoke___024root* vlSelf);

void Vtb_smoke___024root___eval_initial(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_initial\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vtb_smoke___024root___eval_initial__TOP__Vtiming__0(vlSelf);
    Vtb_smoke___024root___eval_initial__TOP__Vtiming__1(vlSelf);
}

void Vtb_smoke___024root____VbeforeTrig_he28a11dc__0(Vtb_smoke___024root* vlSelf, const char* __VeventDescription);
void Vtb_smoke___024root____VbeforeTrig_he28a119d__0(Vtb_smoke___024root* vlSelf, const char* __VeventDescription);

VlCoroutine Vtb_smoke___024root___eval_initial__TOP__Vtiming__0(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_initial__TOP__Vtiming__0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    IData/*31:0*/ tb_smoke__DOT__unnamedblk1_1__DOT____Vrepeat0;
    tb_smoke__DOT__unnamedblk1_1__DOT____Vrepeat0 = 0;
    IData/*31:0*/ tb_smoke__DOT__wait_loop__DOT__unnamedblk1_2__DOT____Vrepeat1;
    tb_smoke__DOT__wait_loop__DOT__unnamedblk1_2__DOT____Vrepeat1 = 0;
    // Body
    vlSelfRef.tb_smoke__DOT__imem_resp_valid = 0U;
    vlSelfRef.tb_smoke__DOT__dmem_resp_valid = 0U;
    vlSelfRef.tb_smoke__DOT__imem_pending = 0U;
    vlSelfRef.tb_smoke__DOT__dmem_pending = 0U;
    vlSelfRef.tb_smoke__DOT__j = 0U;
    while (VL_GTS_III(32, 0x00000100U, vlSelfRef.tb_smoke__DOT__j)) {
        vlSelfRef.tb_smoke__DOT__mem[(0x000000ffU & vlSelfRef.tb_smoke__DOT__j)] = 0U;
        vlSelfRef.tb_smoke__DOT__j = ((IData)(1U) + vlSelfRef.tb_smoke__DOT__j);
    }
    vlSelfRef.tb_smoke__DOT__mem[0U] = 0x10000093U;
    vlSelfRef.tb_smoke__DOT__mem[1U] = 0x00700113U;
    vlSelfRef.tb_smoke__DOT__mem[2U] = 0x00510193U;
    vlSelfRef.tb_smoke__DOT__mem[3U] = 0x40310233U;
    vlSelfRef.tb_smoke__DOT__mem[4U] = 0x40125293U;
    vlSelfRef.tb_smoke__DOT__mem[5U] = 0x00222333U;
    vlSelfRef.tb_smoke__DOT__mem[6U] = 0x002233b3U;
    vlSelfRef.tb_smoke__DOT__mem[7U] = 0x0040a023U;
    vlSelfRef.tb_smoke__DOT__mem[8U] = 0x00008403U;
    vlSelfRef.tb_smoke__DOT__mem[9U] = 0x0000c483U;
    vlSelfRef.tb_smoke__DOT__mem[10U] = 0x00809323U;
    vlSelfRef.tb_smoke__DOT__mem[11U] = 0x0060d503U;
    vlSelfRef.tb_smoke__DOT__mem[12U] = 0x00828463U;
    vlSelfRef.tb_smoke__DOT__mem[13U] = 0x00829463U;
    vlSelfRef.tb_smoke__DOT__mem[14U] = 0x00100073U;
    vlSelfRef.tb_smoke__DOT__mem[15U] = 0x123455b7U;
    vlSelfRef.tb_smoke__DOT__mem[16U] = 0x67858593U;
    vlSelfRef.tb_smoke__DOT__mem[17U] = 0x00b0a423U;
    vlSelfRef.tb_smoke__DOT__mem[18U] = 0x00a0a623U;
    vlSelfRef.tb_smoke__DOT__mem[19U] = 0x0060a823U;
    vlSelfRef.tb_smoke__DOT__mem[20U] = 0x0070aa23U;
    vlSelfRef.tb_smoke__DOT__mem[21U] = 0x0090ac23U;
    vlSelfRef.tb_smoke__DOT__mem[22U] = 0x00100073U;
    tb_smoke__DOT__unnamedblk1_1__DOT____Vrepeat0 = 4U;
    while (VL_LTS_III(32, 0U, tb_smoke__DOT__unnamedblk1_1__DOT____Vrepeat0)) {
        Vtb_smoke___024root____VbeforeTrig_he28a11dc__0(vlSelf, 
                                                        "@(posedge tb_smoke.clk)");
        co_await vlSelfRef.__VtrigSched_he28a11dc__0.trigger(0U, 
                                                             nullptr, 
                                                             "@(posedge tb_smoke.clk)", 
                                                             "C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 
                                                             97);
        tb_smoke__DOT__unnamedblk1_1__DOT____Vrepeat0 
            = (tb_smoke__DOT__unnamedblk1_1__DOT____Vrepeat0 
               - (IData)(1U));
    }
    Vtb_smoke___024root____VbeforeTrig_he28a119d__0(vlSelf, 
                                                    "@(negedge tb_smoke.clk)");
    co_await vlSelfRef.__VtrigSched_he28a119d__0.trigger(0U, 
                                                         nullptr, 
                                                         "@(negedge tb_smoke.clk)", 
                                                         "C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 
                                                         98);
    vlSelfRef.tb_smoke__DOT__rst_n = 1U;
    {
        tb_smoke__DOT__wait_loop__DOT__unnamedblk1_2__DOT____Vrepeat1 = 0x00000190U;
        while (VL_LTS_III(32, 0U, tb_smoke__DOT__wait_loop__DOT__unnamedblk1_2__DOT____Vrepeat1)) {
            Vtb_smoke___024root____VbeforeTrig_he28a11dc__0(vlSelf, 
                                                            "@(posedge tb_smoke.clk)");
            co_await vlSelfRef.__VtrigSched_he28a11dc__0.trigger(0U, 
                                                                 nullptr, 
                                                                 "@(posedge tb_smoke.clk)", 
                                                                 "C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 
                                                                 103);
            if (vlSelfRef.tb_smoke__DOT__trap) {
                goto __Vlabel0;
            }
            tb_smoke__DOT__wait_loop__DOT__unnamedblk1_2__DOT____Vrepeat1 
                = (tb_smoke__DOT__wait_loop__DOT__unnamedblk1_2__DOT____Vrepeat1 
                   - (IData)(1U));
        }
        __Vlabel0: ;
    }
    if (VL_UNLIKELY(((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__trap)))))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:108: Assertion failed in %m: Expected EBREAK trap was not observed\n",3, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000));
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 108, "", false);
    }
    if (VL_UNLIKELY(((0x00000058U != vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc)))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:110: Assertion failed in %m: Unexpected trap PC: got %h expected 00000058\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 110, "", false);
    }
    if (VL_UNLIKELY(((0xfffffffbU != vlSelfRef.tb_smoke__DOT__mem[64U])))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:111: Assertion failed in %m: mem[64] mismatch: %h\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__mem[64U]);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 111, "", false);
    }
    if (VL_UNLIKELY(((0x12345678U != vlSelfRef.tb_smoke__DOT__mem[66U])))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:112: Assertion failed in %m: mem[66] mismatch: %h\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__mem[66U]);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 112, "", false);
    }
    if (VL_UNLIKELY(((0x0000fffbU != vlSelfRef.tb_smoke__DOT__mem[67U])))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:113: Assertion failed in %m: mem[67] mismatch: %h\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__mem[67U]);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 113, "", false);
    }
    if (VL_UNLIKELY(((1U != vlSelfRef.tb_smoke__DOT__mem[68U])))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:114: Assertion failed in %m: mem[68] mismatch: %h\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__mem[68U]);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 114, "", false);
    }
    if (VL_UNLIKELY(((0U != vlSelfRef.tb_smoke__DOT__mem[69U])))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:115: Assertion failed in %m: mem[69] mismatch: %h\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__mem[69U]);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 115, "", false);
    }
    if (VL_UNLIKELY(((0x000000fbU != vlSelfRef.tb_smoke__DOT__mem[70U])))) {
        VL_WRITEF_NX("[%0t] %%Fatal: tb_smoke.sv:116: Assertion failed in %m: mem[70] mismatch: %h\n",4, 'M',vlSymsp->name(),"tb_smoke", 'T',-9
                     , '#',64,VL_TIME_UNITED_Q(1000)
                     , '#',32,vlSelfRef.tb_smoke__DOT__mem[70U]);
        VL_STOP_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 116, "", false);
    }
    VL_WRITEF_NX("BIRTHDAY-CORE smoke test PASSED. PC=%h\n",1
                 , '#',32,vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc);
    VL_FINISH_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 119, "");
    co_return;
}

VlCoroutine Vtb_smoke___024root___eval_initial__TOP__Vtiming__1(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_initial__TOP__Vtiming__1\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    while (VL_LIKELY(!vlSymsp->_vm_contextp__->gotFinish())) {
        co_await vlSelfRef.__VdlySched.delay(0x0000000000001388ULL, 
                                             nullptr, 
                                             "C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 
                                             5);
        vlSelfRef.tb_smoke__DOT__clk = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__clk)));
    }
    co_return;
}

bool Vtb_smoke___024root___trigger_anySet__act(const VlUnpacked<QData/*63:0*/, 1> &in) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___trigger_anySet__act\n"); );
    // Locals
    IData/*31:0*/ n;
    // Body
    n = 0U;
    do {
        if (in[n]) {
            return (1U);
        }
        n = ((IData)(1U) + n);
    } while ((1U > n));
    return (0U);
}

void Vtb_smoke___024root___nba_sequent__TOP__1(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___nba_sequent__TOP__1\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__mem__v0;
    __VdlyVal__tb_smoke__DOT__mem__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__mem__v0;
    __VdlyDim0__tb_smoke__DOT__mem__v0 = 0;
    CData/*0:0*/ __VdlySet__tb_smoke__DOT__mem__v0;
    __VdlySet__tb_smoke__DOT__mem__v0 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__mem__v1;
    __VdlyVal__tb_smoke__DOT__mem__v1 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__mem__v1;
    __VdlyDim0__tb_smoke__DOT__mem__v1 = 0;
    CData/*0:0*/ __VdlySet__tb_smoke__DOT__mem__v1;
    __VdlySet__tb_smoke__DOT__mem__v1 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__mem__v2;
    __VdlyVal__tb_smoke__DOT__mem__v2 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__mem__v2;
    __VdlyDim0__tb_smoke__DOT__mem__v2 = 0;
    CData/*0:0*/ __VdlySet__tb_smoke__DOT__mem__v2;
    __VdlySet__tb_smoke__DOT__mem__v2 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__mem__v3;
    __VdlyVal__tb_smoke__DOT__mem__v3 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__mem__v3;
    __VdlyDim0__tb_smoke__DOT__mem__v3 = 0;
    CData/*0:0*/ __VdlySet__tb_smoke__DOT__mem__v3;
    __VdlySet__tb_smoke__DOT__mem__v3 = 0;
    // Body
    vlSelfRef.__Vdly__tb_smoke__DOT__imem_resp_rdata 
        = vlSelfRef.tb_smoke__DOT__imem_resp_rdata;
    vlSelfRef.__Vdly__tb_smoke__DOT__dmem_resp_rdata 
        = vlSelfRef.tb_smoke__DOT__dmem_resp_rdata;
    __VdlySet__tb_smoke__DOT__mem__v0 = 0U;
    __VdlySet__tb_smoke__DOT__mem__v1 = 0U;
    __VdlySet__tb_smoke__DOT__mem__v2 = 0U;
    __VdlySet__tb_smoke__DOT__mem__v3 = 0U;
    vlSelfRef.__Vdly__tb_smoke__DOT__imem_resp_valid = 0U;
    vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_resp_valid = 1U;
    vlSelfRef.__Vdly__tb_smoke__DOT__dmem_resp_valid = 0U;
    vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_resp_valid = 1U;
    if (((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_valid) 
         & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_ready))) {
        vlSelfRef.__Vdly__tb_smoke__DOT__imem_pending = 1U;
        vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_pending = 1U;
    }
    if (((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_valid) 
         & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_ready))) {
        vlSelfRef.__Vdly__tb_smoke__DOT__dmem_pending = 1U;
        vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_pending = 1U;
    }
    if (vlSelfRef.tb_smoke__DOT__imem_pending) {
        vlSelfRef.__Vdly__tb_smoke__DOT__imem_resp_valid = 1U;
        vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_resp_valid = 1U;
        vlSelfRef.__Vdly__tb_smoke__DOT__imem_resp_rdata 
            = vlSelfRef.tb_smoke__DOT__mem[(0x000000ffU 
                                            & (vlSelfRef.tb_smoke__DOT__imem_pending_addr 
                                               >> 2U))];
        vlSelfRef.__Vdly__tb_smoke__DOT__imem_pending = 0U;
        vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_pending = 1U;
    }
    if (vlSelfRef.tb_smoke__DOT__dmem_pending) {
        vlSelfRef.__Vdly__tb_smoke__DOT__dmem_resp_valid = 1U;
        vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_resp_valid = 1U;
        vlSelfRef.__Vdly__tb_smoke__DOT__dmem_resp_rdata 
            = vlSelfRef.tb_smoke__DOT__mem[(0x000000ffU 
                                            & (vlSelfRef.tb_smoke__DOT__dmem_pending_addr 
                                               >> 2U))];
        vlSelfRef.__Vdly__tb_smoke__DOT__dmem_pending = 0U;
        vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_pending = 1U;
    }
    if (((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_valid) 
         & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)))) {
        if ((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
            vlSelfRef.tb_smoke__DOT__j = 4U;
            if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))) {
                __VdlyVal__tb_smoke__DOT__mem__v0 = 
                    (0x000000ffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q);
                __VdlyDim0__tb_smoke__DOT__mem__v0 
                    = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q 
                                      >> 2U));
                __VdlySet__tb_smoke__DOT__mem__v0 = 1U;
            }
            if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))) {
                __VdlyVal__tb_smoke__DOT__mem__v1 = 
                    (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                                    >> 8U));
                __VdlyDim0__tb_smoke__DOT__mem__v1 
                    = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q 
                                      >> 2U));
                __VdlySet__tb_smoke__DOT__mem__v1 = 1U;
            }
            if ((4U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))) {
                __VdlyVal__tb_smoke__DOT__mem__v2 = 
                    (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                                    >> 0x10U));
                __VdlyDim0__tb_smoke__DOT__mem__v2 
                    = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q 
                                      >> 2U));
                __VdlySet__tb_smoke__DOT__mem__v2 = 1U;
            }
            if ((8U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q))) {
                __VdlyVal__tb_smoke__DOT__mem__v3 = 
                    (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                     >> 0x18U);
                __VdlyDim0__tb_smoke__DOT__mem__v3 
                    = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q 
                                      >> 2U));
                __VdlySet__tb_smoke__DOT__mem__v3 = 1U;
            }
        }
        vlSelfRef.tb_smoke__DOT__dmem_pending_addr 
            = (0xfffffffcU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q);
    }
    if (__VdlySet__tb_smoke__DOT__mem__v0) {
        vlSelfRef.tb_smoke__DOT__mem[__VdlyDim0__tb_smoke__DOT__mem__v0] 
            = ((0xffffff00U & vlSelfRef.tb_smoke__DOT__mem
                [__VdlyDim0__tb_smoke__DOT__mem__v0]) 
               | (IData)(__VdlyVal__tb_smoke__DOT__mem__v0));
    }
    if (__VdlySet__tb_smoke__DOT__mem__v1) {
        vlSelfRef.tb_smoke__DOT__mem[__VdlyDim0__tb_smoke__DOT__mem__v1] 
            = ((0xffff00ffU & vlSelfRef.tb_smoke__DOT__mem
                [__VdlyDim0__tb_smoke__DOT__mem__v1]) 
               | ((IData)(__VdlyVal__tb_smoke__DOT__mem__v1) 
                  << 8U));
    }
    if (__VdlySet__tb_smoke__DOT__mem__v2) {
        vlSelfRef.tb_smoke__DOT__mem[__VdlyDim0__tb_smoke__DOT__mem__v2] 
            = ((0xff00ffffU & vlSelfRef.tb_smoke__DOT__mem
                [__VdlyDim0__tb_smoke__DOT__mem__v2]) 
               | ((IData)(__VdlyVal__tb_smoke__DOT__mem__v2) 
                  << 0x00000010U));
    }
    if (__VdlySet__tb_smoke__DOT__mem__v3) {
        vlSelfRef.tb_smoke__DOT__mem[__VdlyDim0__tb_smoke__DOT__mem__v3] 
            = ((0x00ffffffU & vlSelfRef.tb_smoke__DOT__mem
                [__VdlyDim0__tb_smoke__DOT__mem__v3]) 
               | ((IData)(__VdlyVal__tb_smoke__DOT__mem__v3) 
                  << 0x00000018U));
    }
    if (((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_valid) 
         & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)))) {
        vlSelfRef.tb_smoke__DOT__imem_pending_addr 
            = (0xfffffffcU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q);
    }
}

void Vtb_smoke___024root___nba_sequent__TOP__2(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___nba_sequent__TOP__2\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    IData/*31:0*/ __VdfgRegularize_h6e95ff9d_0_8;
    __VdfgRegularize_h6e95ff9d_0_8 = 0;
    CData/*0:0*/ __VdfgRegularize_h6e95ff9d_0_10;
    __VdfgRegularize_h6e95ff9d_0_10 = 0;
    CData/*0:0*/ __VdfgRegularize_h6e95ff9d_0_11;
    __VdfgRegularize_h6e95ff9d_0_11 = 0;
    CData/*0:0*/ __VdfgRegularize_h6e95ff9d_0_12;
    __VdfgRegularize_h6e95ff9d_0_12 = 0;
    IData/*31:0*/ __VdfgRegularize_h6e95ff9d_0_15;
    __VdfgRegularize_h6e95ff9d_0_15 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 = 0;
    IData/*21:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v0;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v0 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 = 0;
    CData/*7:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v1;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v1 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 = 0;
    IData/*21:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v0;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v0 = 0;
    CData/*7:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v1;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v1 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 = 0;
    IData/*31:0*/ __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7;
    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 = 0;
    CData/*4:0*/ __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7;
    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 = 0;
    // Body
    if (vlSelfRef.tb_smoke__DOT__rst_n) {
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid = 0U;
        if ((4U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
            if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 0U;
            } else if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 0U;
            } else if (vlSelfRef.tb_smoke__DOT__dmem_resp_valid) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata = 0U;
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid = 1U;
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 0U;
            }
        } else if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
            if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
                if ((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)))) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 4U;
                }
            } else if (vlSelfRef.tb_smoke__DOT__dmem_resp_valid) {
                __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dmem_resp_rdata;
                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q;
                vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 = 1U;
                __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q;
                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q;
                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q;
                vlSelfRef.__VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array.enqueue(1U, (IData)(__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v0));
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata 
                    = vlSelfRef.tb_smoke__DOT__dmem_resp_rdata;
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid = 1U;
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 0U;
            }
        } else if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
            if ((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 2U;
            }
        } else if (((3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state)) 
                    & (0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state)))) {
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q 
                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q;
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q 
                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q;
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q 
                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q;
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q 
                = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                  >> 2U));
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q 
                = (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                   >> 0x0aU);
            if (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q) {
                if ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array
                     [(0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                      >> 2U))] & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array
                                                  [
                                                  (0x000000ffU 
                                                   & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                                      >> 2U))] 
                                                  == 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                                   >> 0x0aU)))) {
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__k = 4U;
                    if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q))) {
                        __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 
                            = (0x000000ffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q);
                        __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 
                            = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                              >> 2U));
                        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 = 1U;
                    }
                    if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q))) {
                        __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 
                            = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q 
                                              >> 8U));
                        __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 
                            = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                              >> 2U));
                        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 = 1U;
                    }
                    if ((4U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q))) {
                        __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 
                            = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q 
                                              >> 0x10U));
                        __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 
                            = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                              >> 2U));
                        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 = 1U;
                    }
                    if ((8U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q))) {
                        __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 
                            = (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q 
                               >> 0x18U);
                        __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 
                            = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                              >> 2U));
                        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 = 1U;
                    }
                }
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 3U;
            } else if ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array
                        [(0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                         >> 2U))] & 
                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array
                         [(0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                          >> 2U))] 
                         == (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                             >> 0x0aU)))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                    [(0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                                     >> 2U))];
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid = 1U;
            } else {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 1U;
            }
        }
    } else {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__i = 0U;
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 0U;
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid = 0U;
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q = 0U;
        while (VL_GTS_III(32, 0x00000100U, vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__i)) {
            __VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v1 
                = (0x000000ffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__i);
            vlSelfRef.__VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array.enqueue(0U, (IData)(__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array__v1));
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__i 
                = ((IData)(1U) + vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__i);
        }
    }
    vlSelfRef.__VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array.commit(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array);
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array__v0;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1] 
            = ((0xffffff00U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                [__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1]) 
               | (IData)(__VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1));
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2] 
            = ((0xffff00ffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                [__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2]) 
               | ((IData)(__VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2) 
                  << 8U));
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3] 
            = ((0xff00ffffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                [__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3]) 
               | ((IData)(__VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3) 
                  << 0x00000010U));
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4] 
            = ((0x00ffffffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array
                [__VdlyDim0__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4]) 
               | ((IData)(__VdlyVal__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4) 
                  << 0x00000018U));
    }
    if (vlSelfRef.tb_smoke__DOT__rst_n) {
        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v0 = 1U;
        if ((4U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
            if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
            } else if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
            } else if (vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_valid) {
                if (((~ (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q)) 
                     & (0U != (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q)))) {
                    if ((4U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q))) {
                        if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q))) {
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        } else {
                            __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 
                                = ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q))
                                    ? (0x0000ffffU 
                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted)
                                    : (0x000000ffU 
                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted));
                            __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q;
                            vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 = 1U;
                        }
                    } else if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q))) {
                        if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q))) {
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        } else {
                            __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata;
                            __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q;
                            vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 = 1U;
                        }
                    } else {
                        __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 
                            = ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q))
                                ? (((- (IData)((1U 
                                                & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted 
                                                   >> 0x0fU)))) 
                                    << 0x00000010U) 
                                   | (0x0000ffffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted))
                                : (((- (IData)((1U 
                                                & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted 
                                                   >> 7U)))) 
                                    << 8U) | (0x000000ffU 
                                              & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted)));
                        __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 
                            = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q;
                        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 = 1U;
                    }
                }
                if ((5U != (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                }
            }
        } else if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
            if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
                if ((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state))) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 4U;
                }
            } else if ((0x00000040U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                if ((0x00000020U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    if ((0x00000010U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    } else if ((8U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                                if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                                    if ((0U != (3U 
                                                & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target))) {
                                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                                    } else {
                                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                                        if ((0U != 
                                             (0x0000001fU 
                                              & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                 >> 7U)))) {
                                            __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 
                                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                                            __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 
                                                = (0x0000001fU 
                                                   & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                      >> 7U));
                                            vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 = 1U;
                                        }
                                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                            = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target;
                                    }
                                } else {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                                }
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        }
                    } else if ((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                                if ((IData)(((0U != 
                                              (0x00007000U 
                                               & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) 
                                             | (0U 
                                                != 
                                                (3U 
                                                 & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target))))) {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                                } else {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                                    if ((0U != (0x0000001fU 
                                                & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                   >> 7U)))) {
                                        __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 
                                            = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                                        __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 
                                            = (0x0000001fU 
                                               & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                  >> 7U));
                                        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 = 1U;
                                    }
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target;
                                }
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        }
                    } else if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if (((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal) 
                                 | ((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_taken) 
                                    & (0U != (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target))))) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = ((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_taken)
                                        ? vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target
                                        : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4);
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        }
                    } else {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    }
                } else {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                }
            } else if ((0x00000020U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                if ((0x00000010U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    if ((8U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    } else if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                                if ((0U != (0x0000001fU 
                                            & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                               >> 7U)))) {
                                    __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 
                                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y;
                                    __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 
                                        = (0x0000001fU 
                                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                              >> 7U));
                                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 = 1U;
                                }
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        }
                    } else {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    }
                } else if ((8U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                } else if ((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                } else if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                            = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr;
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q 
                            = (0x23U == (0x0000007fU 
                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr));
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q 
                            = VL_SHIFTL_III(32,32,32, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2, 
                                            (0x00000018U 
                                             & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr 
                                                << 3U)));
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q = 0U;
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q 
                            = (0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                              >> 7U));
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q 
                            = (7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                     >> 0x0000000cU));
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q 
                            = (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr);
                        if ((0x23U == (0x0000007fU 
                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr))) {
                            if ((0U == (7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                              >> 0x0000000cU)))) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q 
                                    = (0x0000000fU 
                                       & ((IData)(1U) 
                                          << (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)));
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            } else if ((1U == (7U & 
                                               (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                >> 0x0000000cU)))) {
                                if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)) {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                                } else {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q 
                                        = (0x0000000fU 
                                           & ((IData)(3U) 
                                              << (2U 
                                                  & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)));
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                                }
                            } else if ((2U == (7U & 
                                               (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                >> 0x0000000cU)))) {
                                if ((0U != (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr))) {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                                } else {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q = 0x0fU;
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                                }
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            }
                        } else if ((0x00004000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else if ((0x00001000U 
                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                                if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)) {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                                } else {
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                                }
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else if ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else if ((0U != (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr))) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else if ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        }
                    } else {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    }
                } else {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                }
            } else if ((0x00000010U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                if ((8U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                } else if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                            if ((0U != (0x0000001fU 
                                        & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                           >> 7U)))) {
                                __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y;
                                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 
                                    = (0x0000001fU 
                                       & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                          >> 7U));
                                vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 = 1U;
                            }
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        }
                    } else {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    }
                } else {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                }
            } else if ((8U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                if ((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        }
                    } else {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                        vlSelfRef.tb_smoke__DOT__trap = 1U;
                    }
                } else {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                }
            } else if ((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                vlSelfRef.tb_smoke__DOT__trap = 1U;
            } else if ((2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr;
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q 
                        = (0x23U == (0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr));
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q 
                        = VL_SHIFTL_III(32,32,32, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2, 
                                        (0x00000018U 
                                         & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr 
                                            << 3U)));
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q = 0U;
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q 
                        = (0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                          >> 7U));
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q 
                        = (7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                 >> 0x0000000cU));
                    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q 
                        = (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr);
                    if ((0x23U == (0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr))) {
                        if ((0U == (7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                          >> 0x0000000cU)))) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                            vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q 
                                = (0x0000000fU & ((IData)(1U) 
                                                  << 
                                                  (3U 
                                                   & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)));
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        } else if ((1U == (7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                 >> 0x0000000cU)))) {
                            if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q 
                                    = (0x0000000fU 
                                       & ((IData)(3U) 
                                          << (2U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)));
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else if ((2U == (7U & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                 >> 0x0000000cU)))) {
                            if ((0U != (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr))) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q = 0x0fU;
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        }
                    } else if ((0x00004000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        } else if ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)) {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                                vlSelfRef.tb_smoke__DOT__trap = 1U;
                            } else {
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                            }
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        }
                    } else if ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        } else if ((0U != (3U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr))) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        }
                    } else if ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
                        if ((1U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)) {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                            vlSelfRef.tb_smoke__DOT__trap = 1U;
                        } else {
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                        }
                    } else {
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 3U;
                        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                            = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4;
                    }
                } else {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                    vlSelfRef.tb_smoke__DOT__trap = 1U;
                }
            } else {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 5U;
                vlSelfRef.tb_smoke__DOT__trap = 1U;
            }
        } else if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state))) {
            if (vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 2U;
                vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata;
            }
        } else if ((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
            vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 1U;
        }
    } else {
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0U;
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr = 0x00000013U;
        vlSelfRef.tb_smoke__DOT__trap = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q = 0U;
        vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v8 = 1U;
    }
    vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_valid 
        = vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid;
    vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata 
        = vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata;
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state 
        = vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state;
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v0) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[0U] = 0U;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7;
    }
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v8) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[0U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[1U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[2U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[3U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[4U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[5U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[6U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[7U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[8U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[9U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[10U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[11U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[12U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[13U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[14U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[15U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[16U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[17U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[18U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[19U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[20U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[21U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[22U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[23U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[24U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[25U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[26U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[27U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[28U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[29U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[30U] = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs[31U] = 0U;
    }
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted 
        = (vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata 
           >> ((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q) 
               << 3U));
    vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_valid 
        = ((1U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state)) 
           | (3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state)));
    if (vlSelfRef.tb_smoke__DOT__rst_n) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid = 0U;
        if ((4U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
            if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 0U;
            } else if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 0U;
            } else if (vlSelfRef.tb_smoke__DOT__imem_resp_valid) {
                vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata = 0U;
                vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid = 1U;
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 0U;
            }
        } else if ((2U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
            if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
                if ((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)))) {
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 4U;
                }
            } else if (vlSelfRef.tb_smoke__DOT__imem_resp_valid) {
                __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 
                    = vlSelfRef.tb_smoke__DOT__imem_resp_rdata;
                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q;
                vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 = 1U;
                __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q;
                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q;
                __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v0 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q;
                vlSelfRef.__VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array.enqueue(1U, (IData)(__VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v0));
                vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata 
                    = vlSelfRef.tb_smoke__DOT__imem_resp_rdata;
                vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid = 1U;
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 0U;
            }
        } else if ((1U & (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state))) {
            if ((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)))) {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 2U;
            }
        } else if (((0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state)) 
                    & (0U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state)))) {
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q 
                = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc;
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q = 0U;
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q = 0U;
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q 
                = (0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                  >> 2U));
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q 
                = (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                   >> 0x0aU);
            if ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array
                 [(0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                  >> 2U))] & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array
                                              [(0x000000ffU 
                                                & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                                   >> 2U))] 
                                              == (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                                  >> 0x0aU)))) {
                vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata 
                    = vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array
                    [(0x000000ffU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                                     >> 2U))];
                vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid = 1U;
            } else {
                vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 1U;
            }
        }
    } else {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__i = 0U;
        vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_valid = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__ic_resp_rdata = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q = 0U;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q = 0U;
        while (VL_GTS_III(32, 0x00000100U, vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__i)) {
            __VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v1 
                = (0x000000ffU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__i);
            vlSelfRef.__VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array.enqueue(0U, (IData)(__VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array__v1));
            vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__i 
                = ((IData)(1U) + vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__i);
        }
    }
    __VdfgRegularize_h6e95ff9d_0_12 = ((0U == (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                               >> 0x00000019U)) 
                                       | (0x20U == 
                                          (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                           >> 0x00000019U)));
    __VdfgRegularize_h6e95ff9d_0_8 = ((((- (IData)(
                                                   (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                    >> 0x0000001fU))) 
                                        << 0x0000000cU) 
                                       | (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                          >> 0x00000014U)) 
                                      & (- (IData)(
                                                   (3U 
                                                    == 
                                                    (3U 
                                                     & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))));
    __VdfgRegularize_h6e95ff9d_0_15 = (0xfffff000U 
                                       & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                          & (- (IData)(
                                                       (3U 
                                                        == 
                                                        (3U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr))))));
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2 
        = ((0U == (0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                  >> 0x00000014U)))
            ? 0U : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs
           [(0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                            >> 0x00000014U))]);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
        = ((0U == (0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                  >> 0x0000000fU)))
            ? 0U : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__regs
           [(0x0000001fU & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                            >> 0x0000000fU))]);
    vlSelfRef.__VdlyCommitQueuetb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array.commit(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state 
        = vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state;
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state 
        = vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state;
    if (vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0;
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array[__VdlyDim0__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0] 
            = __VdlyVal__tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array__v0;
    }
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
        = vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc;
    if ((0x00000040U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal 
            = (IData)((0x00002023U == (0x0000603fU 
                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)));
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm 
            = ((- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                    >> 4U))))) & ((
                                                   (8U 
                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                    ? 
                                                   (((((0x00000ffeU 
                                                        & ((- (IData)(
                                                                      (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                       >> 0x0000001fU))) 
                                                           << 1U)) 
                                                       | (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                          >> 0x0000001fU)) 
                                                      << 0x00000014U) 
                                                     | ((((0x000001feU 
                                                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                              >> 0x0000000bU)) 
                                                          | (1U 
                                                             & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                >> 0x00000014U))) 
                                                         << 0x0000000bU) 
                                                        | (0x000007feU 
                                                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                              >> 0x00000014U)))) 
                                                    & (- (IData)(
                                                                 (7U 
                                                                  == 
                                                                  (7U 
                                                                   & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))))
                                                    : 
                                                   ((4U 
                                                     & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                     ? __VdfgRegularize_h6e95ff9d_0_8
                                                     : 
                                                    ((((- (IData)(
                                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                   >> 0x0000001fU))) 
                                                       << 0x0000000dU) 
                                                      | ((((2U 
                                                            & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                               >> 0x0000001eU)) 
                                                           | (1U 
                                                              & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                 >> 7U))) 
                                                          << 0x0000000bU) 
                                                         | ((0x000007e0U 
                                                             & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                >> 0x00000014U)) 
                                                            | (0x0000001eU 
                                                               & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                  >> 7U))))) 
                                                     & (- (IData)(
                                                                  (3U 
                                                                   == 
                                                                   (3U 
                                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr))))))) 
                                                  & (- (IData)(
                                                               (1U 
                                                                & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                   >> 5U))))));
    } else if ((0x00000020U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal 
            = (IData)(((0x00000013U == (0x0000001fU 
                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) 
                       & ((0x00004000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                           ? ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                               ? (0U != (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                         >> 0x00000019U))
                               : ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                   ? (~ (IData)(__VdfgRegularize_h6e95ff9d_0_12))
                                   : (0U != (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                             >> 0x00000019U))))
                           : ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                               ? (0U != (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                         >> 0x00000019U))
                               : ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                   ? (0U != (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                             >> 0x00000019U))
                                   : (~ (IData)(__VdfgRegularize_h6e95ff9d_0_12)))))));
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm 
            = ((0x00000010U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                ? ((- (IData)((IData)((4U == (0x0000000cU 
                                              & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr))))) 
                   & __VdfgRegularize_h6e95ff9d_0_15)
                : ((((- (IData)((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                 >> 0x0000001fU))) 
                     << 0x0000000cU) | ((0x00000fe0U 
                                         & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                            >> 0x00000014U)) 
                                        | (0x0000001fU 
                                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                              >> 7U)))) 
                   & (- (IData)((IData)((3U == (0x0000000fU 
                                                & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))))));
    } else {
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal 
            = (IData)(((0x00000013U == (0x0000001fU 
                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) 
                       & ((0x00004000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                           ? ((~ ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                   >> 0x0000000dU) 
                                  | (IData)(__VdfgRegularize_h6e95ff9d_0_12))) 
                              & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                 >> 0x0000000cU)) : 
                          ((~ ((0U == (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                       >> 0x00000019U)) 
                               | (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                  >> 0x0000000dU))) 
                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                              >> 0x0000000cU)))));
        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm 
            = ((0x00000010U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                ? (((4U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                     ? __VdfgRegularize_h6e95ff9d_0_15
                     : __VdfgRegularize_h6e95ff9d_0_8) 
                   & (- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                          >> 3U))))))
                : (__VdfgRegularize_h6e95ff9d_0_8 & 
                   ((- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                         >> 3U))))) 
                    & (- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                           >> 2U))))))));
    }
    __VdfgRegularize_h6e95ff9d_0_10 = VL_LTS_III(32, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2);
    __VdfgRegularize_h6e95ff9d_0_11 = (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                       < vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2);
    vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_valid 
        = ((1U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state)) 
           | (3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state)));
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4 
        = ((IData)(4U) + vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr 
        = (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
           + vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target 
        = (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
           + vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_taken 
        = (IData)(((0x00000063U == (0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)) 
                   & ((0x00004000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                       ? ((0x00002000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                           ? ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                               ? (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                  >= vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                               : (IData)(__VdfgRegularize_h6e95ff9d_0_11))
                           : ((0x00001000U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                               ? VL_GTES_III(32, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                               : (IData)(__VdfgRegularize_h6e95ff9d_0_10)))
                       : ((~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                              >> 0x0000000dU)) & ((0x00001000U 
                                                   & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                   ? 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                   != vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                                                   : 
                                                  (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                   == vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2))))));
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target 
        = ((0x67U == (0x0000007fU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr))
            ? (0xfffffffeU & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr)
            : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y 
        = (((0x00000020U & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
             ? ((- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                     >> 3U))))) & (
                                                   ((4U 
                                                     & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                     ? 
                                                    (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm 
                                                     & (- (IData)(
                                                                  (3U 
                                                                   == 
                                                                   (3U 
                                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))))
                                                     : 
                                                    (((0x00004000U 
                                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                       ? 
                                                      ((0x00002000U 
                                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                        ? 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                         & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2 
                                                            & (- (IData)(
                                                                         (0U 
                                                                          == 
                                                                          (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                           >> 0x00000019U))))))
                                                         : 
                                                        ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          | vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2) 
                                                         & (- (IData)(
                                                                      (0U 
                                                                       == 
                                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                        >> 0x00000019U))))))
                                                        : 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        ((0U 
                                                          == 
                                                          (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                           >> 0x00000019U))
                                                          ? 
                                                         (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          >> 
                                                          (0x0000001fU 
                                                           & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2))
                                                          : 
                                                         (VL_SHIFTRS_III(32,32,5, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1, 
                                                                         (0x0000001fU 
                                                                          & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)) 
                                                          & (- (IData)(
                                                                       (0x20U 
                                                                        == 
                                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                         >> 0x00000019U))))))
                                                         : 
                                                        ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          ^ vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2) 
                                                         & (- (IData)(
                                                                      (0U 
                                                                       == 
                                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                        >> 0x00000019U)))))))
                                                       : 
                                                      ((0x00002000U 
                                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                        ? 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        (1U 
                                                         & (- (IData)(
                                                                      ((0U 
                                                                        == 
                                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                         >> 0x00000019U)) 
                                                                       & (IData)(__VdfgRegularize_h6e95ff9d_0_11)))))
                                                         : 
                                                        (1U 
                                                         & (- (IData)(
                                                                      ((0U 
                                                                        == 
                                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                         >> 0x00000019U)) 
                                                                       & (IData)(__VdfgRegularize_h6e95ff9d_0_10))))))
                                                        : 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          << 
                                                          (0x0000001fU 
                                                           & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)) 
                                                         & (- (IData)(
                                                                      (0U 
                                                                       == 
                                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                        >> 0x00000019U)))))
                                                         : 
                                                        ((0U 
                                                          == 
                                                          (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                           >> 0x00000019U))
                                                          ? 
                                                         (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          + vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2)
                                                          : 
                                                         ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                           - vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs2) 
                                                          & (- (IData)(
                                                                       (0x20U 
                                                                        == 
                                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                         >> 0x00000019U))))))))) 
                                                     & (- (IData)(
                                                                  (3U 
                                                                   == 
                                                                   (3U 
                                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))))) 
                                                   & (- (IData)(
                                                                (1U 
                                                                 & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                    >> 4U))))))
             : ((- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                     >> 3U))))) & (
                                                   ((4U 
                                                     & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                     ? 
                                                    (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target 
                                                     & (- (IData)(
                                                                  (3U 
                                                                   == 
                                                                   (3U 
                                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))))
                                                     : 
                                                    (((0x00004000U 
                                                       & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                       ? 
                                                      ((0x00002000U 
                                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                        ? 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm)
                                                         : 
                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                         | vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm))
                                                        : 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        ((0U 
                                                          == 
                                                          (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                           >> 0x00000019U))
                                                          ? 
                                                         (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          >> 
                                                          (0x0000001fU 
                                                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                              >> 0x00000014U)))
                                                          : 
                                                         (VL_SHIFTRS_III(32,32,5, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1, 
                                                                         (0x0000001fU 
                                                                          & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                             >> 0x00000014U))) 
                                                          & (- (IData)(
                                                                       (0x20U 
                                                                        == 
                                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                         >> 0x00000019U))))))
                                                         : 
                                                        (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                         ^ vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm)))
                                                       : 
                                                      ((0x00002000U 
                                                        & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                        ? 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        (1U 
                                                         & (- (IData)(
                                                                      (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                                       < vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm))))
                                                         : 
                                                        (1U 
                                                         & (- (IData)(
                                                                      VL_LTS_III(32, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1, vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__imm)))))
                                                        : 
                                                       ((0x00001000U 
                                                         & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)
                                                         ? 
                                                        ((vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 
                                                          << 
                                                          (0x0000001fU 
                                                           & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                              >> 0x00000014U))) 
                                                         & (- (IData)(
                                                                      (0U 
                                                                       == 
                                                                       (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                        >> 0x00000019U)))))
                                                         : vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr))) 
                                                     & (- (IData)(
                                                                  (3U 
                                                                   == 
                                                                   (3U 
                                                                    & vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr)))))) 
                                                   & (- (IData)(
                                                                (1U 
                                                                 & (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                                                    >> 4U))))))) 
           & (- (IData)((1U & (~ (vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__instr 
                                  >> 6U))))));
}

void Vtb_smoke___024root___timing_ready(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___timing_ready\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1ULL & vlSelfRef.__VactTriggered[0U])) {
        vlSelfRef.__VtrigSched_he28a11dc__0.ready("@(posedge tb_smoke.clk)");
    }
    if ((4ULL & vlSelfRef.__VactTriggered[0U])) {
        vlSelfRef.__VtrigSched_he28a119d__0.ready("@(negedge tb_smoke.clk)");
    }
}

void Vtb_smoke___024root___timing_resume(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___timing_resume\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.__VtrigSched_he28a11dc__0.moveToResumeQueue(
                                                          "@(posedge tb_smoke.clk)");
    vlSelfRef.__VtrigSched_he28a119d__0.moveToResumeQueue(
                                                          "@(negedge tb_smoke.clk)");
    vlSelfRef.__VtrigSched_he28a11dc__0.resume("@(posedge tb_smoke.clk)");
    vlSelfRef.__VtrigSched_he28a119d__0.resume("@(negedge tb_smoke.clk)");
    vlSelfRef.__VdynSched.resume();
    if ((8ULL & vlSelfRef.__VactTriggered[0U])) {
        vlSelfRef.__VdlySched.resume();
    }
}

void Vtb_smoke___024root___trigger_orInto__act_vec_vec(VlUnpacked<QData/*63:0*/, 1> &out, const VlUnpacked<QData/*63:0*/, 1> &in) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___trigger_orInto__act_vec_vec\n"); );
    // Locals
    IData/*31:0*/ n;
    // Body
    n = 0U;
    do {
        out[n] = (out[n] | in[n]);
        n = ((IData)(1U) + n);
    } while ((0U >= n));
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_smoke___024root___dump_triggers__act(const VlUnpacked<QData/*63:0*/, 1> &triggers, const std::string &tag);
#endif  // VL_DEBUG

bool Vtb_smoke___024root___eval_phase__act(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_phase__act\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*0:0*/ __VactExecute;
    // Body
    {
        // Inlined CFunc: _eval_triggers_vec__act
        vlSelfRef.__VactTriggered[0U] = VL_EXTEND_QI(64,8, 
                                                     ((VL_EXTEND_II(4,1, vlSelfRef.__VdynSched.evaluate()) 
                                                       << 4U) 
                                                      | (((vlSelfRef.__VdlySched.awaitingCurrentTime() 
                                                           << 3U) 
                                                          | (((~ (IData)(vlSelfRef.tb_smoke__DOT__clk)) 
                                                              & (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0)) 
                                                             << 2U)) 
                                                         | ((((~ (IData)(vlSelfRef.tb_smoke__DOT__rst_n)) 
                                                              & (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__rst_n__0)) 
                                                             << 1U) 
                                                            | ((IData)(vlSelfRef.tb_smoke__DOT__clk) 
                                                               & (~ (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0)))))));
        vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0 
            = vlSelfRef.tb_smoke__DOT__clk;
        vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__rst_n__0 
            = vlSelfRef.tb_smoke__DOT__rst_n;
        vlSelfRef.__VdynSched.doPostUpdates();
    }
    Vtb_smoke___024root___timing_ready(vlSelf);
    Vtb_smoke___024root___trigger_orInto__act_vec_vec(vlSelfRef.__VactTriggered, vlSelfRef.__VactTriggeredAcc);
#ifdef VL_DEBUG
    if (VL_UNLIKELY(vlSymsp->_vm_contextp__->debug())) {
        Vtb_smoke___024root___dump_triggers__act(vlSelfRef.__VactTriggered, "act"s);
    }
#endif
    Vtb_smoke___024root___trigger_orInto__act_vec_vec(vlSelfRef.__VnbaTriggered, vlSelfRef.__VactTriggered);
    __VactExecute = Vtb_smoke___024root___trigger_anySet__act(vlSelfRef.__VactTriggered);
    if (__VactExecute) {
        vlSelfRef.__VactTriggeredAcc.fill(0ULL);
        Vtb_smoke___024root___timing_resume(vlSelf);
        {
            // Inlined CFunc: _eval_act
            if ((5ULL & vlSelfRef.__VactTriggered[0U])) {
                {
                    // Inlined CFunc: _act_comb__TOP__0
                    vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_ready 
                        = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)));
                    vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_ready 
                        = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)));
                }
            }
        }
    }
    return (__VactExecute);
}

bool Vtb_smoke___024root___eval_phase__inact(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_phase__inact\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*0:0*/ __VinactExecute;
    // Body
    __VinactExecute = vlSelfRef.__VdlySched.awaitingZeroDelay();
    if (__VinactExecute) {
        VL_FATAL_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 2, "", "ZERODLY: Design Verilated with '--no-sched-zero-delay', but #0 delay executed at runtime");
    }
    return (__VinactExecute);
}

void Vtb_smoke___024root___trigger_clear__act(VlUnpacked<QData/*63:0*/, 1> &out) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___trigger_clear__act\n"); );
    // Locals
    IData/*31:0*/ n;
    // Body
    n = 0U;
    do {
        out[n] = 0ULL;
        n = ((IData)(1U) + n);
    } while ((1U > n));
}

bool Vtb_smoke___024root___eval_phase__nba(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_phase__nba\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*0:0*/ __VnbaExecute;
    // Body
    __VnbaExecute = Vtb_smoke___024root___trigger_anySet__act(vlSelfRef.__VnbaTriggered);
    if (__VnbaExecute) {
        {
            // Inlined CFunc: _eval_nba
            if ((3ULL & vlSelfRef.__VnbaTriggered[0U])) {
                {
                    // Inlined CFunc: _nba_sequent__TOP__0
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 = 0U;
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__state;
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v0 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v8 = 0U;
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_valid;
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state;
                    vlSelfRef.__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata 
                        = vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 = 0U;
                    vlSelfRef.__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 = 0U;
                    if ((1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__rst_n)))) {
                        vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__n = 0x00000020U;
                    }
                }
            }
            if ((1ULL & vlSelfRef.__VnbaTriggered[0U])) {
                Vtb_smoke___024root___nba_sequent__TOP__1(vlSelf);
            }
            if ((3ULL & vlSelfRef.__VnbaTriggered[0U])) {
                Vtb_smoke___024root___nba_sequent__TOP__2(vlSelf);
                vlSelfRef.__Vm_traceActivity[1U] = 1U;
            }
            if ((1ULL & vlSelfRef.__VnbaTriggered[0U])) {
                {
                    // Inlined CFunc: _nba_sequent__TOP__3
                    vlSelfRef.tb_smoke__DOT__dmem_resp_rdata 
                        = vlSelfRef.__Vdly__tb_smoke__DOT__dmem_resp_rdata;
                    vlSelfRef.tb_smoke__DOT__dmem_resp_valid 
                        = (((IData)(vlSelfRef.__Vdly__tb_smoke__DOT__dmem_resp_valid) 
                            & (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_resp_valid)) 
                           | ((IData)(vlSelfRef.tb_smoke__DOT__dmem_resp_valid) 
                              & (~ (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_resp_valid))));
                    vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_resp_valid = 0U;
                    vlSelfRef.tb_smoke__DOT__dmem_pending 
                        = (((IData)(vlSelfRef.__Vdly__tb_smoke__DOT__dmem_pending) 
                            & (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_pending)) 
                           | ((IData)(vlSelfRef.tb_smoke__DOT__dmem_pending) 
                              & (~ (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_pending))));
                    vlSelfRef.__VdlyMask__tb_smoke__DOT__dmem_pending = 0U;
                    vlSelfRef.tb_smoke__DOT__imem_resp_rdata 
                        = vlSelfRef.__Vdly__tb_smoke__DOT__imem_resp_rdata;
                    vlSelfRef.tb_smoke__DOT__imem_resp_valid 
                        = (((IData)(vlSelfRef.__Vdly__tb_smoke__DOT__imem_resp_valid) 
                            & (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_resp_valid)) 
                           | ((IData)(vlSelfRef.tb_smoke__DOT__imem_resp_valid) 
                              & (~ (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_resp_valid))));
                    vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_resp_valid = 0U;
                    vlSelfRef.tb_smoke__DOT__imem_pending 
                        = (((IData)(vlSelfRef.__Vdly__tb_smoke__DOT__imem_pending) 
                            & (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_pending)) 
                           | ((IData)(vlSelfRef.tb_smoke__DOT__imem_pending) 
                              & (~ (IData)(vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_pending))));
                    vlSelfRef.__VdlyMask__tb_smoke__DOT__imem_pending = 0U;
                }
            }
            if ((5ULL & vlSelfRef.__VnbaTriggered[0U])) {
                {
                    // Inlined CFunc: _nba_comb__TOP__0
                    vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_ready 
                        = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)));
                    vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_ready 
                        = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)));
                }
            }
        }
        Vtb_smoke___024root___trigger_clear__act(vlSelfRef.__VnbaTriggered);
    }
    return (__VnbaExecute);
}

void Vtb_smoke___024root___eval(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    IData/*31:0*/ __VnbaIterCount;
    // Body
    __VnbaIterCount = 0U;
    do {
        if (VL_UNLIKELY(((0x00002710U < __VnbaIterCount)))) {
#ifdef VL_DEBUG
            Vtb_smoke___024root___dump_triggers__act(vlSelfRef.__VnbaTriggered, "nba"s);
#endif
            VL_FATAL_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 2, "", "DIDNOTCONVERGE: NBA region did not converge after '--converge-limit' of 10000 tries");
        }
        __VnbaIterCount = ((IData)(1U) + __VnbaIterCount);
        vlSelfRef.__VinactIterCount = 0U;
        do {
            if (VL_UNLIKELY(((0x00002710U < vlSelfRef.__VinactIterCount)))) {
                VL_FATAL_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 2, "", "DIDNOTCONVERGE: Inactive region did not converge after '--converge-limit' of 10000 tries");
            }
            vlSelfRef.__VinactIterCount = ((IData)(1U) 
                                           + vlSelfRef.__VinactIterCount);
            vlSelfRef.__VactIterCount = 0U;
            do {
                if (VL_UNLIKELY(((0x00002710U < vlSelfRef.__VactIterCount)))) {
#ifdef VL_DEBUG
                    Vtb_smoke___024root___dump_triggers__act(vlSelfRef.__VactTriggered, "act"s);
#endif
                    VL_FATAL_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 2, "", "DIDNOTCONVERGE: Active region did not converge after '--converge-limit' of 10000 tries");
                }
                vlSelfRef.__VactIterCount = ((IData)(1U) 
                                             + vlSelfRef.__VactIterCount);
                vlSelfRef.__VactPhaseResult = Vtb_smoke___024root___eval_phase__act(vlSelf);
            } while (vlSelfRef.__VactPhaseResult);
            vlSelfRef.__VinactPhaseResult = Vtb_smoke___024root___eval_phase__inact(vlSelf);
        } while (vlSelfRef.__VinactPhaseResult);
        vlSelfRef.__VnbaPhaseResult = Vtb_smoke___024root___eval_phase__nba(vlSelf);
    } while (vlSelfRef.__VnbaPhaseResult);
}

void Vtb_smoke___024root____VbeforeTrig_he28a11dc__0(Vtb_smoke___024root* vlSelf, const char* __VeventDescription) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root____VbeforeTrig_he28a11dc__0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    VlUnpacked<QData/*63:0*/, 1> __VTmp;
    // Body
    __VTmp[0U] = (QData)((IData)(((((~ (IData)(vlSelfRef.tb_smoke__DOT__clk)) 
                                    & (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0)) 
                                   << 2U) | ((IData)(vlSelfRef.tb_smoke__DOT__clk) 
                                             & (~ (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0))))));
    vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0 
        = vlSelfRef.tb_smoke__DOT__clk;
    if ((1ULL & __VTmp[0U])) {
        vlSelfRef.__VtrigSched_he28a11dc__0.ready(__VeventDescription);
        vlSelfRef.__VtrigSched_he28a11dc__0.ready(__VeventDescription);
    }
    if ((4ULL & __VTmp[0U])) {
        vlSelfRef.__VtrigSched_he28a119d__0.ready(__VeventDescription);
    }
    vlSelfRef.__VactTriggeredAcc[0U] = (vlSelfRef.__VactTriggeredAcc[0U] 
                                        | __VTmp[0U]);
}

void Vtb_smoke___024root____VbeforeTrig_he28a119d__0(Vtb_smoke___024root* vlSelf, const char* __VeventDescription) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root____VbeforeTrig_he28a119d__0\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    VlUnpacked<QData/*63:0*/, 1> __VTmp;
    // Body
    __VTmp[0U] = (QData)((IData)(((((~ (IData)(vlSelfRef.tb_smoke__DOT__clk)) 
                                    & (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0)) 
                                   << 2U) | ((IData)(vlSelfRef.tb_smoke__DOT__clk) 
                                             & (~ (IData)(vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0))))));
    vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0 
        = vlSelfRef.tb_smoke__DOT__clk;
    if ((1ULL & __VTmp[0U])) {
        vlSelfRef.__VtrigSched_he28a11dc__0.ready(__VeventDescription);
        vlSelfRef.__VtrigSched_he28a11dc__0.ready(__VeventDescription);
    }
    if ((4ULL & __VTmp[0U])) {
        vlSelfRef.__VtrigSched_he28a119d__0.ready(__VeventDescription);
    }
    vlSelfRef.__VactTriggeredAcc[0U] = (vlSelfRef.__VactTriggeredAcc[0U] 
                                        | __VTmp[0U]);
}

#ifdef VL_DEBUG
void Vtb_smoke___024root___eval_debug_assertions(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_debug_assertions\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}
#endif  // VL_DEBUG
