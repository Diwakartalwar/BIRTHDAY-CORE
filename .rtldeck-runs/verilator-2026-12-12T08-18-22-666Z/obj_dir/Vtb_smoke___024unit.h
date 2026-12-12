// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vtb_smoke.h for the primary calling header

#ifndef VERILATED_VTB_SMOKE___024UNIT_H_
#define VERILATED_VTB_SMOKE___024UNIT_H_  // guard

#include "verilated.h"
#include "verilated_timing.h"


class Vtb_smoke__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vtb_smoke___024unit final {
  public:

    // INTERNAL VARIABLES
    Vtb_smoke__Syms* vlSymsp;
    const char* vlNamep;

    // CONSTRUCTORS
    Vtb_smoke___024unit();
    ~Vtb_smoke___024unit();
    void ctor(Vtb_smoke__Syms* symsp, const char* namep);
    void dtor();
    VL_UNCOPYABLE(Vtb_smoke___024unit);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
