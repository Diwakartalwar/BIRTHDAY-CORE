// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtb_smoke.h for the primary calling header

#include "Vtb_smoke__pch.h"

void Vtb_smoke___024root___timing_ready(Vtb_smoke___024root* vlSelf);

VL_ATTR_COLD void Vtb_smoke___024root___eval_static(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_static\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    {
        // Inlined CFunc: _eval_static__TOP
        vlSelfRef.tb_smoke__DOT__clk = 0U;
        vlSelfRef.tb_smoke__DOT__rst_n = 0U;
    }
    vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0 = 0U;
    vlSelfRef.__Vtrigprevexpr___TOP__tb_smoke__DOT__rst_n__0 = 0U;
    Vtb_smoke___024root___timing_ready(vlSelf);
    do {
        vlSelfRef.__VactTriggeredAcc[vlSelfRef.__Vi] 
            = vlSelfRef.__VactTriggered[vlSelfRef.__Vi];
        vlSelfRef.__Vi = ((IData)(1U) + vlSelfRef.__Vi);
    } while ((0U >= vlSelfRef.__Vi));
}

VL_ATTR_COLD void Vtb_smoke___024root___eval_final(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_final\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_smoke___024root___dump_triggers__stl(const VlUnpacked<QData/*63:0*/, 1> &triggers, const std::string &tag);
#endif  // VL_DEBUG
VL_ATTR_COLD bool Vtb_smoke___024root___eval_phase__stl(Vtb_smoke___024root* vlSelf);

VL_ATTR_COLD void Vtb_smoke___024root___eval_settle(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_settle\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    IData/*31:0*/ __VstlIterCount;
    // Body
    __VstlIterCount = 0U;
    vlSelfRef.__VstlFirstIteration = 1U;
    do {
        if (VL_UNLIKELY(((0x00002710U < __VstlIterCount)))) {
#ifdef VL_DEBUG
            Vtb_smoke___024root___dump_triggers__stl(vlSelfRef.__VstlTriggered, "stl"s);
#endif
            VL_FATAL_MT("C:\\developments\\BIRTHDAY-CORE\\tb\\tb_smoke.sv", 2, "", "DIDNOTCONVERGE: Settle region did not converge after '--converge-limit' of 10000 tries");
        }
        __VstlIterCount = ((IData)(1U) + __VstlIterCount);
        vlSelfRef.__VstlPhaseResult = Vtb_smoke___024root___eval_phase__stl(vlSelf);
        vlSelfRef.__VstlFirstIteration = 0U;
    } while (vlSelfRef.__VstlPhaseResult);
}

VL_ATTR_COLD bool Vtb_smoke___024root___trigger_anySet__stl(const VlUnpacked<QData/*63:0*/, 1> &in);

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_smoke___024root___dump_triggers__stl(const VlUnpacked<QData/*63:0*/, 1> &triggers, const std::string &tag) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___dump_triggers__stl\n"); );
    // Body
    if ((1U & (~ (IData)(Vtb_smoke___024root___trigger_anySet__stl(triggers))))) {
        VL_DBG_MSGS("         No '" + tag + "' region triggers active\n");
    }
    if ((1U & (IData)(triggers[0U]))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 0 is active: Internal 'stl' trigger - first iteration\n");
    }
}
#endif  // VL_DEBUG

VL_ATTR_COLD bool Vtb_smoke___024root___trigger_anySet__stl(const VlUnpacked<QData/*63:0*/, 1> &in) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___trigger_anySet__stl\n"); );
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

VL_ATTR_COLD void Vtb_smoke___024root___stl_sequent__TOP__0(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___stl_sequent__TOP__0\n"); );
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
    // Body
    vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_valid 
        = ((1U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state)) 
           | (3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_icache__DOT__state)));
    vlSelfRef.tb_smoke__DOT__dut__DOT__imem_req_ready 
        = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__imem_pending)));
    vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_valid 
        = ((1U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state)) 
           | (3U == (IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_dcache__DOT__state)));
    vlSelfRef.tb_smoke__DOT__dut__DOT__dmem_req_ready 
        = (1U & (~ (IData)(vlSelfRef.tb_smoke__DOT__dmem_pending)));
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4 
        = ((IData)(4U) + vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__pc);
    vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted 
        = (vlSelfRef.tb_smoke__DOT__dut__DOT__dc_resp_rdata 
           >> ((IData)(vlSelfRef.tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q) 
               << 3U));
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

VL_ATTR_COLD bool Vtb_smoke___024root___eval_phase__stl(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___eval_phase__stl\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Locals
    CData/*0:0*/ __VstlExecute;
    // Body
    {
        // Inlined CFunc: _eval_triggers_vec__stl
        vlSelfRef.__VstlTriggered[0U] = ((0xfffffffffffffffeULL 
                                          & vlSelfRef.__VstlTriggered[0U]) 
                                         | (IData)((IData)(vlSelfRef.__VstlFirstIteration)));
    }
#ifdef VL_DEBUG
    if (VL_UNLIKELY(vlSymsp->_vm_contextp__->debug())) {
        Vtb_smoke___024root___dump_triggers__stl(vlSelfRef.__VstlTriggered, "stl"s);
    }
#endif
    __VstlExecute = Vtb_smoke___024root___trigger_anySet__stl(vlSelfRef.__VstlTriggered);
    if (__VstlExecute) {
        {
            // Inlined CFunc: _eval_stl
            if ((1ULL & vlSelfRef.__VstlTriggered[0U])) {
                Vtb_smoke___024root___stl_sequent__TOP__0(vlSelf);
                {
                    // Inlined CFunc: __Vm_traceActivitySetAll
                    vlSelfRef.__Vm_traceActivity[0U] = 1U;
                    vlSelfRef.__Vm_traceActivity[1U] = 1U;
                }
            }
        }
    }
    return (__VstlExecute);
}

bool Vtb_smoke___024root___trigger_anySet__act(const VlUnpacked<QData/*63:0*/, 1> &in);

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtb_smoke___024root___dump_triggers__act(const VlUnpacked<QData/*63:0*/, 1> &triggers, const std::string &tag) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___dump_triggers__act\n"); );
    // Body
    if ((1U & (~ (IData)(Vtb_smoke___024root___trigger_anySet__act(triggers))))) {
        VL_DBG_MSGS("         No '" + tag + "' region triggers active\n");
    }
    if ((1U & (IData)(triggers[0U]))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 0 is active: @(posedge tb_smoke.clk)\n");
    }
    if ((1U & (IData)((triggers[0U] >> 1U)))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 1 is active: @(negedge tb_smoke.rst_n)\n");
    }
    if ((1U & (IData)((triggers[0U] >> 2U)))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 2 is active: @(negedge tb_smoke.clk)\n");
    }
    if ((1U & (IData)((triggers[0U] >> 3U)))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 3 is active: @([true] __VdlySched.awaitingCurrentTime())\n");
    }
    if ((1U & (IData)((triggers[0U] >> 4U)))) {
        VL_DBG_MSGS("         '" + tag + "' region trigger index 4 is active: @([true] __VdynSched.evaluate())\n");
    }
}
#endif  // VL_DEBUG

VL_ATTR_COLD void Vtb_smoke___024root___ctor_var_reset(Vtb_smoke___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtb_smoke___024root___ctor_var_reset\n"); );
    Vtb_smoke__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    const uint64_t __VscopeHash = VL_MURMUR64_HASH(vlSelf->vlNamep);
    vlSelf->tb_smoke__DOT__imem_resp_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 17167935445797785446ull);
    vlSelf->tb_smoke__DOT__imem_resp_rdata = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3723987104600900125ull);
    vlSelf->tb_smoke__DOT__dmem_resp_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 7715170984888334459ull);
    vlSelf->tb_smoke__DOT__dmem_resp_rdata = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 5885601424373451669ull);
    vlSelf->tb_smoke__DOT__trap = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 8772954841946711865ull);
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__mem[__Vi0] = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 349049953418113621ull);
    }
    vlSelf->tb_smoke__DOT__imem_pending_addr = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 11020981990422325562ull);
    vlSelf->tb_smoke__DOT__dmem_pending_addr = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 7539189737016695195ull);
    vlSelf->tb_smoke__DOT__imem_pending = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4270383567070269212ull);
    vlSelf->tb_smoke__DOT__dmem_pending = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 17802144002038410961ull);
    vlSelf->tb_smoke__DOT__j = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 7146161413486370804ull);
    vlSelf->tb_smoke__DOT__dut__DOT__imem_req_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 16766584794659312957ull);
    vlSelf->tb_smoke__DOT__dut__DOT__imem_req_ready = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 127996506076850670ull);
    vlSelf->tb_smoke__DOT__dut__DOT__dmem_req_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 6201171896382892081ull);
    vlSelf->tb_smoke__DOT__dut__DOT__dmem_req_ready = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4501712742185801899ull);
    vlSelf->tb_smoke__DOT__dut__DOT__ic_resp_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 2280638190341193911ull);
    vlSelf->tb_smoke__DOT__dut__DOT__ic_resp_rdata = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 190351065148340044ull);
    vlSelf->tb_smoke__DOT__dut__DOT__dc_resp_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 15386240503480435055ull);
    vlSelf->tb_smoke__DOT__dut__DOT__dc_resp_rdata = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 1942645105782373783ull);
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array[__Vi0] = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 9466206314402027738ull);
    }
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_array[__Vi0] = VL_SCOPED_RAND_RESET_I(22, __VscopeHash, 13230927019964936265ull);
    }
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__valid_array[__Vi0] = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 12835697902524513582ull);
    }
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = VL_SCOPED_RAND_RESET_I(3, __VscopeHash, 2352691847438849739ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__addr_q = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 9302411437487475842ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__wdata_q = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3907115132724671521ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__wstrb_q = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 16790965546322172510ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__index_q = VL_SCOPED_RAND_RESET_I(8, __VscopeHash, 13925052864081055166ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__tag_q = VL_SCOPED_RAND_RESET_I(22, __VscopeHash, 12896254232966212831ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__i = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 4542186822476059402ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_dcache__DOT__k = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 2712703281481690494ull);
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array[__Vi0] = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 17405414745392569721ull);
    }
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_array[__Vi0] = VL_SCOPED_RAND_RESET_I(22, __VscopeHash, 9798526261339536285ull);
    }
    for (int __Vi0 = 0; __Vi0 < 256; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__valid_array[__Vi0] = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 16642317744922238618ull);
    }
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__state = VL_SCOPED_RAND_RESET_I(3, __VscopeHash, 14112457026742096913ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__addr_q = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 15228663811111205547ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__wdata_q = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3397766260228447994ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__wstrb_q = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 7529881342932635906ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__index_q = VL_SCOPED_RAND_RESET_I(8, __VscopeHash, 15039863567290598557ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__tag_q = VL_SCOPED_RAND_RESET_I(22, __VscopeHash, 8265517076305391871ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__i = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 2164760303464678920ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_icache__DOT__k = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 17912084855570588712ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__state = VL_SCOPED_RAND_RESET_I(3, __VscopeHash, 14517675500481915507ull);
    for (int __Vi0 = 0; __Vi0 < 32; ++__Vi0) {
        vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__regs[__Vi0] = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 9500067649356275295ull);
    }
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__pc = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 8461957671934291576ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__instr = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 18388680813362760644ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__mem_addr_q = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 13883613478856793865ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wdata_q = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 15866979753307477760ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__mem_wstrb_q = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 12829926516142957728ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__mem_write_q = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 11732796780739916872ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__load_rd_q = VL_SCOPED_RAND_RESET_I(5, __VscopeHash, 6390899358930872517ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__load_funct3_q = VL_SCOPED_RAND_RESET_I(3, __VscopeHash, 13031347084664112112ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__load_offset_q = VL_SCOPED_RAND_RESET_I(2, __VscopeHash, 6444714127412248675ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__rs1 = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 11271487741165838102ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__rs2 = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3816820113346562080ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__imm = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 8987914133179779662ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__alu_y = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3287714123653956738ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__pc_plus4 = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 17446007048881285896ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__eff_addr = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 14992139197065074852ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__jump_target = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 14818976535711152907ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__branch_target = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3433311536562143569ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__branch_taken = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4237448635957316479ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__alu_illegal = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 5558263659136234753ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__load_shifted = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 3194100881181215744ull);
    vlSelf->tb_smoke__DOT__dut__DOT__u_core__DOT__n = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 2286656012398836361ull);
    vlSelf->__Vdly__tb_smoke__DOT__imem_resp_valid = 0;
    vlSelf->__VdlyMask__tb_smoke__DOT__imem_resp_valid = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dmem_resp_valid = 0;
    vlSelf->__VdlyMask__tb_smoke__DOT__dmem_resp_valid = 0;
    vlSelf->__Vdly__tb_smoke__DOT__imem_pending = 0;
    vlSelf->__VdlyMask__tb_smoke__DOT__imem_pending = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dmem_pending = 0;
    vlSelf->__VdlyMask__tb_smoke__DOT__dmem_pending = 0;
    vlSelf->__Vdly__tb_smoke__DOT__imem_resp_rdata = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dmem_resp_rdata = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_valid = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dut__DOT__u_dcache__DOT__state = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dut__DOT__dc_resp_rdata = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dut__DOT__u_icache__DOT__state = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__state = 0;
    vlSelf->__Vdly__tb_smoke__DOT__dut__DOT__u_core__DOT__pc = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v0 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v1 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v2 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v3 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_dcache__DOT__data_array__v4 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_icache__DOT__data_array__v0 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v0 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v1 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v2 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v3 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v4 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v5 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v6 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v7 = 0;
    vlSelf->__VdlySet__tb_smoke__DOT__dut__DOT__u_core__DOT__regs__v8 = 0;
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        vlSelf->__VstlTriggered[__Vi0] = 0;
    }
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        vlSelf->__VactTriggered[__Vi0] = 0;
    }
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        vlSelf->__VactTriggeredAcc[__Vi0] = 0;
    }
    vlSelf->__Vtrigprevexpr___TOP__tb_smoke__DOT__clk__0 = 0;
    vlSelf->__Vtrigprevexpr___TOP__tb_smoke__DOT__rst_n__0 = 0;
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        vlSelf->__VnbaTriggered[__Vi0] = 0;
    }
    vlSelf->__Vi = 0;
    for (int __Vi0 = 0; __Vi0 < 2; ++__Vi0) {
        vlSelf->__Vm_traceActivity[__Vi0] = 0;
    }
}
