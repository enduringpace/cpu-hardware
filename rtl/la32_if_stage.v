module la32_if_stage #(
    parameter [31:0] RESET_PC = 32'h1c00_0000
) (
    input  wire        clk,
    input  wire        rst,
    input  wire        redirect,
    input  wire [31:0] target_pc,
    input  wire        id_allowin,
    output wire        if_pop,
    output wire [31:0] if_pc,
    output wire [31:0] if_instr,
    output wire        if_empty_wait,
    output wire        if_full_wait,
    output wire [2:0]  dropped_fetches,

    output wire        i_req_valid,
    input  wire        i_req_ready,
    output wire [31:0] i_req_addr,
    input  wire        i_rsp_valid,
    input  wire [31:0] i_rsp_instr
);
    reg [31:0] fetch_pc;
    reg        pending;
    reg [31:0] req_pc;

    reg [1:0]  q_count;
    reg [63:0] q_head;
    reg [63:0] q_tail;

    wire       q_nonempty = q_count != 0;
    wire       if_push = !rst && !redirect && pending && i_rsp_valid;
    wire       req_fire = i_req_valid && i_req_ready;

    // A response consumes its reserved FIFO slot on this edge, even if a new
    // request is accepted on the same edge. The old req_pc tags that response.
    wire [2:0] used_after_pop = {1'b0, q_count} + {2'b0, pending}
                              - {2'b0, if_pop};

    assign if_pop = !rst && !redirect && q_nonempty && id_allowin;
    assign {if_pc, if_instr} = q_head;
    assign i_req_addr = fetch_pc;
    assign i_req_valid = !rst && !redirect && (used_after_pop < 3'd2);

    assign if_empty_wait = !rst && !redirect && id_allowin && !q_nonempty;
    assign if_full_wait = !rst && !redirect && !id_allowin && q_nonempty;
    assign dropped_fetches = !rst && redirect
                           ? ({1'b0, q_count} + {2'b0, pending}) : 3'd0;

    always @(posedge clk) begin
        if (rst) begin
            fetch_pc <= RESET_PC;
            pending <= 1'b0;
            q_count <= 2'd0;
        end else if (redirect) begin
            fetch_pc <= target_pc;
            pending <= 1'b0;
            q_count <= 2'd0;
        end else begin
            pending <= req_fire;
            if (req_fire) begin
                req_pc <= fetch_pc;
                fetch_pc <= fetch_pc + 32'd4;
            end

            case ({if_push, if_pop})
                2'b10: begin
                    if (q_count == 0)
                        q_head <= {req_pc, i_rsp_instr};
                    else
                        q_tail <= {req_pc, i_rsp_instr};
                    q_count <= q_count + 2'd1;
                end
                2'b01: begin
                    if (q_count == 2)
                        q_head <= q_tail;
                    q_count <= q_count - 2'd1;
                end
                2'b11: begin
                    if (q_count == 2) begin
                        q_head <= q_tail;
                        q_tail <= {req_pc, i_rsp_instr};
                    end else begin
                        q_head <= {req_pc, i_rsp_instr};
                    end
                end
                default: ;
            endcase
        end
    end

`ifndef SYNTHESIS
    always @(posedge clk) begin
        if (!rst) begin
            if (i_rsp_valid !== pending)
                $fatal(1, "IMEM fixed-latency response violated at PC %08x", fetch_pc);
            if (({1'b0, q_count} + {2'b0, pending}) > 3'd2)
                $fatal(1, "IF FIFO credit overflow");
        end
    end
`endif
endmodule
