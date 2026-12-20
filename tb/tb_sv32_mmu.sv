`timescale 1ns/1ps
module tb_sv32_mmu;
    logic        clk = 0;
    logic        rst_n = 0;
    always #5 clk = ~clk;

    logic [31:0] satp;
    logic [1:0]  priv_mode;
    logic        mstatus_sum, mstatus_mxr, sfence_vma;
    logic        req_valid, resp_valid, resp_fault;
    logic [31:0] req_vaddr;
    logic [1:0]  req_type;
    logic [33:0] resp_paddr;

    logic        ptw_req_valid, ptw_req_ready, ptw_resp_valid;
    logic [33:0] ptw_req_paddr;
    logic [31:0] ptw_resp_rdata;

    sv32_mmu dut (
        .clk(clk), .rst_n(rst_n),
        .satp(satp), .priv_mode(priv_mode),
        .mstatus_sum(mstatus_sum), .mstatus_mxr(mstatus_mxr),
        .sfence_vma(sfence_vma),
        .req_valid(req_valid), .req_vaddr(req_vaddr), .req_type(req_type),
        .resp_valid(resp_valid), .resp_paddr(resp_paddr), .resp_fault(resp_fault),
        .ptw_req_valid(ptw_req_valid), .ptw_req_ready(ptw_req_ready),
        .ptw_req_paddr(ptw_req_paddr),
        .ptw_resp_valid(ptw_resp_valid), .ptw_resp_err(1'b0),
        .ptw_resp_rdata(ptw_resp_rdata)
    );

    // 16 KiB physical memory holding root PT at 0x1000, L0 PT at 0x2000
    logic [31:0] pmem [0:4095];
    logic        pend;
    logic [33:0] paddr_q;
    integer      i;

    assign ptw_req_ready = !pend;

    always_ff @(posedge clk) begin
        ptw_resp_valid <= 1'b0;
        if (!rst_n) begin
            pend <= 1'b0;
        end else begin
            if (ptw_req_valid && ptw_req_ready) begin
                pend    <= 1'b1;
                paddr_q <= ptw_req_paddr;
            end else if (pend) begin
                ptw_resp_valid <= 1'b1;
                ptw_resp_rdata <= pmem[paddr_q[13:2]];
                pend           <= 1'b0;
            end
        end
    end

    task automatic translate(input logic [31:0] va, input logic [1:0] atype,
                             output logic [33:0] pa, output logic flt);
        begin
            @(negedge clk);
            req_valid = 1'b1;
            req_vaddr = va;
            req_type  = atype;
            #1;
            while (!resp_valid) begin
                @(posedge clk);
                #1;
            end
            pa = resp_paddr;
            flt = resp_fault;
            @(posedge clk);
            req_valid = 1'b0;
        end
    endtask

    logic [33:0] pa;
    logic        flt;

    initial begin
        for (i = 0; i < 4096; i = i + 1) pmem[i] = 32'd0;
        // Root PT at PPN=1 (0x1000):
        //   VPN1=0 -> non-leaf pointer to L0 PT at PPN=2 (0x2000)
        pmem[(32'h1000 >> 2) + 0] = (32'd2 << 10) | 32'h01; // V=1
        //   VPN1=1 -> 4 MiB superpage mapping 0x0040_0000 -> 0x0080_0000 (PPN=0x800, S-mode RWXAD)
        pmem[(32'h1000 >> 2) + 1] = (32'h800 << 10) | 32'hCF; // D,A,X,W,R,V
        // L0 PT at PPN=2 (0x2000):
        //   VPN0=5 (0x0000_5xxx) -> PPN=0x12 (0x0001_2xxx), U-mode R+W+A+D (no X)
        pmem[(32'h2000 >> 2) + 5] = (32'h12 << 10) | 32'hD7; // D,A,U,W,R,V

        satp        = 32'h8000_0001; // Sv32, root PPN=1
        priv_mode   = 2'b00;         // U-mode
        mstatus_sum = 1'b0;
        mstatus_mxr = 1'b0;
        sfence_vma  = 1'b0;
        req_valid   = 1'b0;

        repeat (2) @(posedge clk);
        rst_n = 1'b1;

        // 1. Bare mode in M-mode
        priv_mode = 2'b11;
        translate(32'h0000_5123, 2'b01, pa, flt);
        if (flt || pa !== 34'h0000_5123) $fatal(1, "M-mode bare failed");

        // 2. U-mode 2-level PTW load on 0x0000_5123 -> 0x0001_2123
        priv_mode = 2'b00;
        translate(32'h0000_5123, 2'b01, pa, flt);
        if (flt || pa !== 34'h0001_2123) $fatal(1, "U-mode 4K translate failed: pa=%h flt=%b", pa, flt);

        // 3. TLB hit execute permission fault (U-page has no X bit)
        translate(32'h0000_5124, 2'b00, pa, flt);
        if (!flt) $fatal(1, "Expected execute fault on non-X page");

        // 4. S-mode access to U-page: faults without SUM, succeeds with SUM=1
        priv_mode = 2'b01;
        translate(32'h0000_5123, 2'b01, pa, flt);
        if (!flt) $fatal(1, "Expected S-mode fault on U-page with SUM=0");
        mstatus_sum = 1'b1;
        translate(32'h0000_5123, 2'b01, pa, flt);
        if (flt || pa !== 34'h0001_2123) $fatal(1, "Expected S-mode SUM=1 hit");

        // 5. 4 MiB superpage: 0x0045_6789 -> 0x0085_6789
        translate(32'h0045_6789, 2'b01, pa, flt);
        if (flt || pa !== 34'h0085_6789) $fatal(1, "Superpage failed: pa=%h flt=%b", pa, flt);

        // 6. SFENCE.VMA flushes TLB cleanly
        @(negedge clk);
        sfence_vma = 1'b1;
        @(posedge clk);
        @(negedge clk);
        sfence_vma = 1'b0;
        if (dut.tlb_valid_q != 16'd0) $fatal(1, "SFENCE.VMA did not clear TLB");

        // 7. Unmapped address page-faults
        translate(32'h00C0_0000, 2'b01, pa, flt);
        if (!flt) $fatal(1, "Expected page fault on unmapped address");

        $display("PASS tb_sv32_mmu (7 checks)");
        $finish;
    end
endmodule
