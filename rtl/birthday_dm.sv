`timescale 1ns/1ps
// Minimal RISC-V External Debug Module (Debug Spec 0.13 subset) for birthday_core.
// Exposes a DMI register interface (dmcontrol, dmstatus, abstractcs, command, data0)
// and drives the core's halt/resume/abstract-register debug ports.
module birthday_dm (
    input  logic        clk,
    input  logic        rst_n,

    // Debug Module Interface (DMI)
    input  logic        dmi_req_valid,
    input  logic        dmi_req_write,
    input  logic [6:0]  dmi_req_addr,
    input  logic [31:0] dmi_req_wdata,
    output logic        dmi_req_ready,
    output logic        dmi_resp_valid,
    output logic [31:0] dmi_resp_rdata,
    output logic [1:0]  dmi_resp_op,

    // Core Debug Port
    output logic        dbg_halt_req,
    output logic        dbg_resume_req,
    input  logic        dbg_halted,
    output logic        dbg_reg_req,
    output logic        dbg_reg_write,
    output logic [15:0] dbg_reg_addr,
    output logic [31:0] dbg_reg_wdata,
    input  logic [31:0] dbg_reg_rdata,
    input  logic        dbg_reg_ready
);
    // Standard DMI register addresses (Debug Spec 0.13)
    localparam logic [6:0] DMI_DATA0      = 7'h04;
    localparam logic [6:0] DMI_DMCONTROL  = 7'h10;
    localparam logic [6:0] DMI_DMSTATUS   = 7'h11;
    localparam logic [6:0] DMI_ABSTRACTCS = 7'h16;
    localparam logic [6:0] DMI_COMMAND    = 7'h17;

    // cmderr encodings
    localparam logic [2:0] CMDERR_NONE    = 3'd0;
    localparam logic [2:0] CMDERR_NOTSUP  = 3'd2;
    localparam logic [2:0] CMDERR_HALTRES = 3'd4;

    logic        dmactive_q;
    logic        haltreq_q;
    logic        resume_pulse_q;
    logic        resumeack_q;
    logic [31:0] data0_q;
    logic [2:0]  cmderr_q;

    // Abstract command execution FSM
    typedef enum logic [1:0] {CMD_IDLE, CMD_REQ, CMD_WAIT} cmd_state_t;
    cmd_state_t cmd_state_q;
    logic        cmd_write_q;
    logic [15:0] cmd_regno_q;

    assign dmi_req_ready  = 1'b1;
    assign dbg_halt_req   = dmactive_q && haltreq_q;
    assign dbg_resume_req = dmactive_q && resume_pulse_q;
    assign dbg_reg_req    = (cmd_state_q == CMD_REQ);
    assign dbg_reg_write  = cmd_write_q;
    assign dbg_reg_addr   = cmd_regno_q;
    assign dbg_reg_wdata  = data0_q;

    // dmstatus: version=2 (0.13), authenticated=1, single hart
    wire [31:0] dmstatus_val = {
        14'd0,
        resumeack_q,   // [17] allresumeack
        resumeack_q,   // [16] anyresumeack
        4'd0,
        !dbg_halted,   // [11] allrunning
        !dbg_halted,   // [10] anyrunning
        dbg_halted,    // [9]  allhalted
        dbg_halted,    // [8]  anyhalted
        1'b1,          // [7]  authenticated
        3'd0,
        4'd2           // [3:0] version = 0.13
    };

    wire [31:0] abstractcs_val = {
        19'd0,
        (cmd_state_q != CMD_IDLE), // [12] busy
        1'b0,
        cmderr_q,                  // [10:8] cmderr
        4'd0,
        4'd1                       // [3:0] datacount = 1
    };

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dmactive_q     <= 1'b0;
            haltreq_q      <= 1'b0;
            resume_pulse_q <= 1'b0;
            resumeack_q    <= 1'b0;
            data0_q        <= 32'd0;
            cmderr_q       <= CMDERR_NONE;
            cmd_state_q    <= CMD_IDLE;
            cmd_write_q    <= 1'b0;
            cmd_regno_q    <= 16'd0;
            dmi_resp_valid <= 1'b0;
            dmi_resp_rdata <= 32'd0;
            dmi_resp_op    <= 2'd0;
        end else begin
            resume_pulse_q <= 1'b0;
            dmi_resp_valid <= 1'b0;

            // Abstract register command state machine
            case (cmd_state_q)
                CMD_IDLE: ;
                CMD_REQ: begin
                    if (dbg_reg_ready) begin
                        if (!cmd_write_q) data0_q <= dbg_reg_rdata;
                        cmd_state_q <= CMD_IDLE;
                    end else begin
                        cmd_state_q <= CMD_WAIT;
                    end
                end
                CMD_WAIT: begin
                    if (dbg_reg_ready) begin
                        if (!cmd_write_q) data0_q <= dbg_reg_rdata;
                        cmd_state_q <= CMD_IDLE;
                    end
                end
                default: cmd_state_q <= CMD_IDLE;
            endcase

            // DMI transactions
            if (dmi_req_valid) begin
                dmi_resp_valid <= 1'b1;
                dmi_resp_op    <= 2'd0;
                dmi_resp_rdata <= 32'd0;
                if (!dmi_req_write) begin
                    case (dmi_req_addr)
                        DMI_DATA0:      dmi_resp_rdata <= data0_q;
                        DMI_DMCONTROL:  dmi_resp_rdata <= {haltreq_q, 30'd0, dmactive_q};
                        DMI_DMSTATUS:   dmi_resp_rdata <= dmstatus_val;
                        DMI_ABSTRACTCS: dmi_resp_rdata <= abstractcs_val;
                        default:        dmi_resp_rdata <= 32'd0;
                    endcase
                end else begin
                    case (dmi_req_addr)
                        DMI_DATA0: data0_q <= dmi_req_wdata;
                        DMI_DMCONTROL: begin
                            dmactive_q <= dmi_req_wdata[0];
                            if (!dmi_req_wdata[0]) begin
                                haltreq_q   <= 1'b0;
                                resumeack_q <= 1'b0;
                                cmderr_q    <= CMDERR_NONE;
                                cmd_state_q <= CMD_IDLE;
                            end else begin
                                haltreq_q <= dmi_req_wdata[31];
                                if (dmi_req_wdata[30] && !dmi_req_wdata[31] && dbg_halted) begin
                                    resume_pulse_q <= 1'b1;
                                    resumeack_q    <= 1'b1;
                                end else if (dmi_req_wdata[31]) begin
                                    resumeack_q <= 1'b0;
                                end
                            end
                        end
                        DMI_ABSTRACTCS: begin
                            // W1C cmderr bits [10:8]
                            if (dmi_req_wdata[10:8] != 3'd0)
                                cmderr_q <= CMDERR_NONE;
                        end
                        DMI_COMMAND: begin
                            if (cmderr_q == CMDERR_NONE && cmd_state_q == CMD_IDLE) begin
                                // Access Register: cmdtype=0, aarsize=2 (32-bit), transfer=1
                                if ((dmi_req_wdata[31:24] == 8'h00) &&
                                    (dmi_req_wdata[22:20] == 3'd2) &&
                                    dmi_req_wdata[17]) begin
                                    if (!dbg_halted) begin
                                        cmderr_q <= CMDERR_HALTRES;
                                    end else begin
                                        cmd_write_q <= dmi_req_wdata[16];
                                        cmd_regno_q <= dmi_req_wdata[15:0];
                                        cmd_state_q <= CMD_REQ;
                                    end
                                end else begin
                                    cmderr_q <= CMDERR_NOTSUP;
                                end
                            end
                        end
                        default: ;
                    endcase
                end
            end
        end
    end
endmodule
