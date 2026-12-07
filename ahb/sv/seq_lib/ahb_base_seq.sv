// Class co so cua cac sequence AHB.

`ifndef AHB_BASE_SEQ_SV
`define AHB_BASE_SEQ_SV

class ahb_base_seq extends uvm_sequence #(ahb_seq_item);
  `uvm_object_utils(ahb_base_seq)

  ahb_agent_cfg cfg;   // cau hinh cua agent (lay tu sequencer)

  function new(string name = "ahb_base_seq");
    super.new(name);
  endfunction

  // Cau hinh cua agent ma sequencer cua no dang chay sequence nay (null neu khong co)
  function ahb_agent_cfg get_cfg();
    ahb_master_sequencer msqr;
    ahb_slave_sequencer  ssqr;
    if (cfg == null && m_sequencer != null) begin
      if ($cast(msqr, m_sequencer))      cfg = msqr.cfg;
      else if ($cast(ssqr, m_sequencer)) cfg = ssqr.cfg;
    end
    return cfg;
  endfunction

  // Do rong bus du lieu tinh bang byte (HSIZE lon nhat)
  function int unsigned bus_bytes();
    return (get_cfg() == null) ? 4 : cfg.data_width / 8;
  endfunction

  function ahb_seq_item new_item(string name = "item");
    return ahb_seq_item::type_id::create(name);
  endfunction

  // 2^size byte cua transfer tai addr, lay tu cac byte lane cua HRDATA
  function logic [AHB_MAX_DATA_WIDTH-1:0] lane_data(logic [AHB_MAX_DATA_WIDTH-1:0] bus,
                                                    bit [AHB_MAX_ADDR_WIDTH-1:0] addr, ahb_size_e size);
    int unsigned lane = addr % bus_bytes();
    logic [AHB_MAX_DATA_WIDTH-1:0] v = '0;
    for (int b = 0; b < (1 << size); b++) v[b*8 +: 8] = bus[(lane + b)*8 +: 8];
    return v;
  endfunction
endclass : ahb_base_seq

`endif // AHB_BASE_SEQ_SV
