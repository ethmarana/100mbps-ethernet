//wrapper around txtop in order to generate ethernet packets to send 

module packet_gen (
    input  logic       clk,     
    input  logic       reset,    
    input  logic       tx_run,  // SW0
    output wire [3:0]  led,
    output wire [1:0]  bits_out, 
    output wire        tx_enable 
);

    // briefly holds the transmitter in reset
    logic [15:0] startup = 16'hFFFF;

    // synchronizes the physical reset button with reset 
    (* ASYNC_REG = "TRUE" *)
    logic [1:0] button_sync = 2'b11;

    wire core_reset = (startup != 0) || button_sync[1];

    always_ff @(posedge clk) begin
        button_sync <= {button_sync[0], reset};

        if (startup != 0)
            startup <= startup - 1'b1;
    end

    // synchronize SW0 and require about 5 ms of stability at 50 MHz.
    (* ASYNC_REG = "TRUE" *)
    logic [1:0] run_sync = 0;
    logic [17:0] stable_count;
    logic run_enabled;

    always_ff @(posedge clk) begin
        run_sync <= {run_sync[0], tx_run};
        if (core_reset) begin
            stable_count <= 0;
            run_enabled <= 0;
        end else if (run_sync[1] == run_enabled) begin
            stable_count <= 0;
        end else if (&stable_count) begin
            run_enabled <= run_sync[1];
            stable_count <= 0;
        end else begin
            stable_count <= stable_count + 1'b1;
        end
    end

    // Board diagnostics. Stretch the short RMII TX_EN pulse for visibility.
    logic [24:0] heartbeat = 0;
    logic [22:0] tx_hold = 0;
    always_ff @(posedge clk) begin
        heartbeat <= heartbeat + 1'b1;
        if (core_reset)
            tx_hold <= 0;
        else if (tx_enable)
            tx_hold <= 23'd5_000_000;
        else if (tx_hold != 0)
            tx_hold <= tx_hold - 1'b1;
    end
    assign led[0] = tx_run;
    assign led[1] = heartbeat[24];
    assign led[2] = run_enabled;
    assign led[3] = |tx_hold;

    localparam logic [25:0] INTERVAL_LAST = 26'd49_999_999;
    logic [25:0] wait_count;
    logic [5:0]  byte_index;
    logic        sending;

    wire [7:0] wr_data;
    wire       wr_valid;
    wire       wr_last;
    wire       wr_ready;

    // 60-byte Ethernet frame, excluding the generated FCS:
    // Destination: FF:FF:FF:FF:FF:FF (broadcast)
    // Source: 02:00:00:00:00:01
    // EtherType: 0x88B5 (experimental)
    // Payload: 00, 01, 02, ... 2D
    function automatic logic [7:0] frame_byte(
        input logic [5:0] index
    );
        if (index < 6)
            frame_byte = 8'hFF;
        else begin
            case (index)
                6: frame_byte = 8'h02;
                7,8,9,10: frame_byte = 8'h00;
                11: frame_byte = 8'h01;
                12: frame_byte = 8'h88;
                13: frame_byte = 8'hB5;
                default: frame_byte = {2'b00, index} - 8'd14;
            endcase
        end
    endfunction

    assign wr_data = frame_byte(byte_index);
    assign wr_valid = sending && !core_reset;
    assign wr_last = sending && (byte_index == 6'd59);

    always_ff @(posedge clk) begin
        if (core_reset) begin
            wait_count <= INTERVAL_LAST;
            byte_index <= 0;
            sending <= 0;
        end else if (!sending) begin
            // waits approximately one second between frames.
            // only gate new frames. Leave the FIFO and MAC running.
            if (!run_enabled) begin
                wait_count <= INTERVAL_LAST;
            end else if (wait_count == INTERVAL_LAST) begin
                wait_count <= 0;
                byte_index <= 0;
                sending <= 1;
            end else begin
                wait_count <= wait_count + 1'b1;
            end
        end else if (wr_ready) begin
            // advances only when the FIFO accepts this byte.
            if (byte_index == 6'd59) begin
                byte_index <= 0;
                sending <= 0;
            end else begin
                byte_index <= byte_index + 1'b1;
            end
        end
    end

    // start with complete frames buffered for bring-up.
    txtop #(
        .CUT_THROUGH(0),
        .START_THRESHOLD(1)
    ) mac (
        .clk       (clk),
        .reset     (core_reset),
        .wr_data   (wr_data),
        .wr_valid  (wr_valid),
        .wr_last   (wr_last),
        .wr_ready  (wr_ready),
        .bits_out  (bits_out),
        .tx_enable (tx_enable)
    );

endmodule