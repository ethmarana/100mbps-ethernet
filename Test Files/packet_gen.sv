//wrapper around txtop in order to generate ethernet packets to send 

module packet_gen (
    input  logic       clk,     
    input  logic       reset,    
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
            wait_count <= 0;
            byte_index <= 0;
            sending <= 0;
        end else if (!sending) begin
            // waits approximately one second between frames.
            if (wait_count == 26'd49_999_999) begin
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