// Class co so cua cac sequence AXI.

`ifndef AXI_BASE_SEQ_SV
`define AXI_BASE_SEQ_SV

class axi_base_seq extends uvm_sequence #(axi_seq_item);
  `uvm_object_utils(axi_base_seq)

  axi_agent_cfg cfg;    // cau hinh cua agent (lay tu sequencer)
  bit           lite;   // 1: item luon la AXI4-Lite bat ke giao thuc cua agent

  function new(string name = "axi_base_seq");
    super.new(name);
  endfunction

  // Cau hinh cua agent ma sequencer cua no dang chay sequence nay (null neu khong co)
  function axi_agent_cfg get_cfg();
    axi_master_sequencer msqr;
    axi_slave_sequencer  ssqr;
    if (cfg == null && m_sequencer != null) begin
      if ($cast(msqr, m_sequencer))      cfg = msqr.cfg;
      else if ($cast(ssqr, m_sequencer)) cfg = ssqr.cfg;
    end
    return cfg;
  endfunction

  // Do rong bus du lieu tinh bang byte
  function int unsigned bus_bytes();
    return (get_cfg() == null) ? `AXI_IF_DATA_WIDTH / 8 : cfg.data_width / 8;
  endfunction

  // Item theo bus cua agent (do rong du lieu, giao thuc)
  function axi_seq_item new_item(string name = "item");
    axi_seq_item it = axi_seq_item::type_id::create(name);
    it.data_width = bus_bytes() * 8;
    if (lite || (get_cfg() != null && cfg.protocol == AXI4_LITE)) it.protocol = AXI4_LITE;
    return it;
  endfunction
endclass : axi_base_seq

`endif // AXI_BASE_SEQ_SV
