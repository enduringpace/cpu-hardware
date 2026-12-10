window.LA32_RTL_DETAIL = {
  id: 'id-ex',
  label: 'ID/EX 逻辑',
  width: 1780,
  height: 1030,
  nodes: [
    { id: 'dec', type: 'block', x: 251, y: 65, w: 128, h: 110, name: 'u_decode', caption: 'DECODE + CTL PACK', pins: {
      left: [['insn', 'INSTR[31:0]', 46]],
      right: [['ra', 'RA[4:0]', 21], ['use_a', 'USE_A', 52], ['payload', 'CTL/IMM/RD', 71]]
    } },
    { id: 'use_a_nz', type: 'block', x: 750, y: 100, w: 122, h: 30, name: 'use_a && ra != 0', pins: {
      left: [['ra', 'RA[4:0]', 12], ['use', 'USE', 23]], right: [['out', 'Y', 16]]
    } },
    { id: 'wb_mux', type: 'mux', x: 505, y: 192, w: 74, h: 116, name: 'a_wb', caption: 'MUX[31:0]', pins: {
      left: [['i0', '0', 22], ['i1', '1', 66]], right: [['o', 'Y', 43]], bottom: [['sel', 'S', 35]]
    } },
    { id: 'mem_mux', type: 'mux', x: 719, y: 205, w: 74, h: 118, name: 'a_mem', caption: 'MUX[31:0]', pins: {
      left: [['i0', '0', 30], ['i1', '1', 78]], right: [['o', 'Y', 43]], bottom: [['sel', 'S', 34]]
    } },
    { id: 'ex_mux', type: 'mux', x: 927, y: 218, w: 74, h: 118, name: 'a_ex', caption: 'MUX[31:0]', pins: {
      left: [['i0', '0', 30], ['i1', '1', 81]], right: [['o', 'Y', 38]], bottom: [['sel', 'S', 33]]
    } },
    { id: 'a_used_mux', type: 'mux', x: 1130, y: 222, w: 74, h: 100, name: 'a_used', caption: 'MUX[31:0]', pins: {
      left: [['i0', '0', 14], ['i1', '1', 34]], right: [['o', 'Y', 34]], bottom: [['sel', 'S', 37]]
    } },
    { id: 'payload_reg', type: 'reg', x: 1410, y: 102, w: 150, h: 220, name: 'id_ex_payload', caption: '185-bit DFFE', pins: {
      left: [['payload', 'D_CTL/IMM/RD', 34], ['b', 'D_B[31:0]', 111], ['a', 'D_A[31:0]', 154], ['enable', 'CE', 194]],
      right: [['q_payload', 'Q_CTL/IMM/RD', 34], ['q_b', 'Q_B[31:0]', 111], ['q_a', 'Q_A[31:0]', 154]],
      bottom: [['clock', 'CLK', 68]]
    } },
    { id: 'wb_match', type: 'block', x: 391, y: 429, w: 106, h: 68, name: 'match_wb', caption: 'RA = RD · V · WE', pins: {
      left: [['ra', 'RA[4:0]', 21], ['producer', 'V/WE/RD', 48]], right: [['hit', 'HIT', 32]]
    } },
    { id: 'mem_match', type: 'block', x: 391, y: 528, w: 106, h: 68, name: 'match_mem', caption: 'RA = RD · V · WE', pins: {
      left: [['ra', 'RA[4:0]', 21], ['producer', 'V/WE/RD', 48]], right: [['hit', 'HIT', 32]]
    } },
    { id: 'ex_match', type: 'block', x: 391, y: 627, w: 106, h: 68, name: 'match_ex', caption: 'RA = RD · V · WE', pins: {
      left: [['ra', 'RA[4:0]', 21], ['producer', 'V/WE/RD', 48]], right: [['hit', 'HIT', 32]]
    } },
    { id: 'mem_gate', type: 'and', x: 774, y: 588, w: 60, h: 44, name: 'fwd_mem', pins: {
      left: [['ready', '', 12], ['en', '', 32]], right: [['out', '', 22]]
    } },
    { id: 'ex_gate', type: 'and', x: 944, y: 711, w: 62, h: 42, name: 'fwd_ex', pins: {
      left: [['ready', '', 12], ['en', '', 32]], right: [['out', '', 21]]
    } },
    { id: 'mem_ready_mux', type: 'mux', x: 867, y: 533, w: 78, h: 98, name: 'r_mem', pins: {
      left: [['i0', '0', 18], ['i1', '1', 77]], right: [['o', 'Y', 52]], bottom: [['sel', 'S', 35]]
    } },
    { id: 'ex_ready_mux', type: 'mux', x: 1033, y: 563, w: 78, h: 105, name: 'r_ex', pins: {
      left: [['i0', '0', 22], ['i1', '1', 74]], right: [['o', 'Y', 46]], bottom: [['sel', 'S', 35]]
    } },
    { id: 'a_ready_mux', type: 'mux', x: 1200, y: 550, w: 76, h: 104, name: 'r_used', pins: {
      left: [['i0', '0', 20], ['i1', '1', 59]], right: [['o', 'Y', 59]], bottom: [['sel', 'S', 36]]
    } },
    { id: 'adv', type: 'and', x: 340, y: 808, w: 58, h: 52, name: 'ex_release', pins: {
      left: [['ex', '', 14], ['mem', '', 40]], right: [['out', '', 26]]
    } },
    { id: 'inv_valid', type: 'not', x: 340, y: 888, w: 58, h: 38, name: 'ex_empty', pins: {
      left: [['in', '', 19]], right: [['out', '', 19]]
    } },
    { id: 'accept', type: 'or', x: 552, y: 816, w: 60, h: 66, name: 'ex_accept', pins: {
      left: [['release', '', 18], ['empty', '', 51]], right: [['out', '', 33]]
    } },
    { id: 'flush', type: 'or', x: 540, y: 952, w: 56, h: 52, name: 'block_issue', pins: {
      left: [['rst', '', 16], ['redirect', '', 38]], right: [['out', '', 26]]
    } },
    { id: 'run', type: 'not', x: 648, y: 960, w: 53, h: 38, name: 'run_issue', pins: {
      left: [['block', '', 18]], right: [['out', '', 18]]
    } },
    { id: 'issue', type: 'and', x: 1243, y: 776, w: 91, h: 133, name: 'issue_en', caption: 'AND5', pins: {
      left: [['a', '', 22], ['b', '', 44], ['valid', '', 67], ['accept', '', 88], ['run', '', 112]],
      right: [['fire', '', 67]]
    } },
    { id: 'valid_reg', type: 'reg', x: 1410, y: 567, w: 150, h: 142, name: 'id_ex_valid', caption: 'DFF · SRST/CE', pins: {
      left: [['data', 'D', 18], ['enable', 'CE', 68], ['reset', 'RST', 106]],
      right: [['state', 'Q', 31]], bottom: [['clock', 'CLK', 73]]
    } }
  ],
  ports: [
    { id: 'clk', x: 140, y: 34, side: 'in', label: 'clk' },
    { id: 'insn', x: 140, y: 111, side: 'in', label: 'instr[31:0]' },
    { id: 'b_value', x: 140, y: 178, side: 'in', label: 'src_b[31:0]' },
    { id: 'rf', x: 140, y: 214, side: 'in', label: 'rf_a[31:0]' },
    { id: 'wb_data', x: 140, y: 258, side: 'in', label: 'wb_data[31:0]' },
    { id: 'mem_data', x: 140, y: 283, side: 'in', label: 'mem_data[31:0]' },
    { id: 'ex_data', x: 140, y: 299, side: 'in', label: 'ex_data[31:0]' },
    { id: 'wb_prod', x: 140, y: 477, side: 'in', label: 'WB V/WE/RD[4:0]' },
    { id: 'mem_prod', x: 140, y: 576, side: 'in', label: 'MEM V/WE/RD[4:0]' },
    { id: 'mem_ready', x: 140, y: 600, side: 'in', label: 'mem_result_ready' },
    { id: 'ex_prod', x: 140, y: 675, side: 'in', label: 'EX V/WE/RD[4:0]' },
    { id: 'ex_ready', x: 140, y: 723, side: 'in', label: 'ex_result_ready' },
    { id: 'forward', x: 140, y: 753, side: 'in', label: 'FORWARD_EN' },
    { id: 'b_ready', x: 140, y: 779, side: 'in', label: 'b_ready' },
    { id: 'ex_ready_go', x: 140, y: 822, side: 'in', label: 'ex_ready_go' },
    { id: 'mem_allowin', x: 140, y: 848, side: 'in', label: 'mem_allowin' },
    { id: 'id_valid', x: 140, y: 791, side: 'in', label: 'id_valid' },
    { id: 'rst', x: 140, y: 968, side: 'in', label: 'rst' },
    { id: 'redirect', x: 140, y: 990, side: 'in', label: 'redirect' },
    { id: 'zero', x: 1070, y: 236, side: 'in', label: "32'd0" },
    { id: 'one', x: 674, y: 551, side: 'in', label: "1'b1" },
    { id: 'rf_index', x: 1649, y: 68, side: 'out', label: 'ra[4:0]' },
    { id: 'ex_payload', x: 1649, y: 136, side: 'out', label: 'ex_ctl_imm_rd' },
    { id: 'ex_b', x: 1649, y: 213, side: 'out', label: 'ex_b[31:0]' },
    { id: 'ex_a', x: 1649, y: 256, side: 'out', label: 'ex_a[31:0]' },
    { id: 'ex_valid', x: 1649, y: 598, side: 'out', label: 'ex_valid' },
    { id: 'id_fire', x: 1649, y: 843, side: 'out', label: 'id_fire' }
  ],
  nets: [
    { id: 'instr[31:0]', bus: true, paths: [['insn', 'dec.insn']] },
    { id: 'ra[4:0]', bus: true, paths: [
      ['dec.ra', [492, 86], [492, 68], 'rf_index'], [[430, 86], [430, 385], [340, 385], [340, 648], 'ex_match.ra'],
      [[470, 86], [470, 112], 'use_a_nz.ra'], [[340, 450], 'wb_match.ra'], [[340, 549], 'mem_match.ra']
    ], junctions: [[430, 86], [470, 86], [340, 450], [340, 549]], labels: [[350, 381, 'ra[4:0]']] },
    { id: 'use_a', paths: [['dec.use_a', [414, 117], [414, 123], 'use_a_nz.use']] },
    { id: 'use_a_nz', paths: [
      ['use_a_nz.out', [1290, 116], [1290, 682], [1236, 682], 'a_ready_mux.sel'],
      [[1290, 384], [1167, 384], 'a_used_mux.sel']
    ], junctions: [[1290, 384]], labels: [[920, 111, 'use_a_nz']] },
    { id: 'ctl_imm_rd', bus: true, paths: [['dec.payload', 'payload_reg.payload']], labels: [[560, 131, 'ctl_imm_rd']] },
    { id: 'src_b[31:0]', bus: true, paths: [['b_value', [1300, 178], [1300, 213], 'payload_reg.b']] },
    { id: 'rf_a[31:0]', bus: true, paths: [['rf', 'wb_mux.i0']] },
    { id: 'wb_data[31:0]', bus: true, paths: [['wb_data', 'wb_mux.i1']] },
    { id: 'mem_data[31:0]', bus: true, paths: [['mem_data', [480, 283], [480, 350], [699, 350], [699, 283], 'mem_mux.i1']] },
    { id: 'ex_data[31:0]', bus: true, paths: [['ex_data', [460, 299], [460, 372], [904, 372], [904, 299], 'ex_mux.i1']] },
    { id: 'a_wb[31:0]', bus: true, paths: [['wb_mux.o', 'mem_mux.i0']] },
    { id: 'a_mem[31:0]', bus: true, paths: [['mem_mux.o', 'ex_mux.i0']] },
    { id: 'a_ex[31:0]', bus: true, paths: [['ex_mux.o', 'a_used_mux.i1']] },
    { id: "32'd0", bus: true, paths: [['zero', 'a_used_mux.i0']] },
    { id: 'src_a[31:0]', bus: true, paths: [['a_used_mux.o', 'payload_reg.a']], labels: [[1310, 251, 'src_a[31:0]']] },
    { id: 'ex_ctl_imm_rd', bus: true, paths: [['payload_reg.q_payload', 'ex_payload']] },
    { id: 'ex_a[31:0]', bus: true, paths: [['payload_reg.q_a', 'ex_a']] },
    { id: 'ex_b[31:0]', bus: true, paths: [['payload_reg.q_b', 'ex_b']] },
    { id: 'wb_prod {V,WE,RD}', bus: true, paths: [['wb_prod', 'wb_match.producer']] },
    { id: 'mem_prod {V,WE,RD}', bus: true, paths: [['mem_prod', 'mem_match.producer']] },
    { id: 'ex_prod {V,WE,RD}', bus: true, paths: [['ex_prod', 'ex_match.producer']] },
    { id: 'wb_hit', paths: [['wb_match.hit', [540, 461], 'wb_mux.sel']] },
    { id: 'mem_hit', paths: [
      ['mem_match.hit', [753, 560], 'mem_mux.sel'], [[753, 560], [753, 686], [902, 686], 'mem_ready_mux.sel']
    ], junctions: [[753, 560]], labels: [[531, 555, 'mem_hit']] },
    { id: 'ex_hit', paths: [
      ['ex_match.hit', [960, 659], 'ex_mux.sel'], [[960, 659], [960, 692], [1068, 692], 'ex_ready_mux.sel']
    ], junctions: [[960, 659]], labels: [[590, 654, 'ex_hit']] },
    { id: "1'b1", paths: [
      ['one', [707, 551], [707, 517], [829, 517], [829, 551], 'mem_ready_mux.i0'],
      [[829, 517], [1130, 517], [1130, 570], 'a_ready_mux.i0']
    ], junctions: [[829, 517]] },
    { id: 'mem_result_ready', paths: [['mem_ready', 'mem_gate.ready']] },
    { id: 'ex_result_ready', paths: [['ex_ready', 'ex_gate.ready']] },
    { id: 'FORWARD_EN', paths: [
      ['forward', [730, 753], [921, 753], [921, 743], 'ex_gate.en'], [[730, 753], [730, 620], 'mem_gate.en']
    ], junctions: [[730, 753]] },
    { id: 'mem_ready_p1', paths: [['mem_gate.out', 'mem_ready_mux.i1']] },
    { id: 'ex_ready_p1', paths: [['ex_gate.out', [1015, 637], 'ex_ready_mux.i1']] },
    { id: 'a_mem_ready', paths: [['mem_ready_mux.o', 'ex_ready_mux.i0']] },
    { id: 'a_ex_ready', paths: [['ex_ready_mux.o', 'a_ready_mux.i1']] },
    { id: 'a_ready', paths: [['a_ready_mux.o', [1305, 609], [1305, 730], [1152, 730], [1152, 798], 'issue.a']], labels: [[1162, 724, 'a_ready']] },
    { id: 'b_ready', paths: [['b_ready', [1168, 779], [1168, 820], 'issue.b']] },
    { id: 'ex_ready_go', paths: [['ex_ready_go', 'adv.ex']] },
    { id: 'mem_allowin', paths: [['mem_allowin', 'adv.mem']] },
    { id: 'ex_release', paths: [['adv.out', 'accept.release']] },
    { id: 'ex_empty', paths: [['inv_valid.out', [480, 907], [480, 867], 'accept.empty']] },
    { id: 'ex_allowin', paths: [
      ['accept.out', [1022, 849], [1022, 864], 'issue.accept'],
      [[1022, 864], [1022, 931], [1375, 931], [1375, 635], 'valid_reg.enable']
    ], junctions: [[1022, 864]], labels: [[725, 844, 'ex_allowin']] },
    { id: 'id_valid', paths: [['id_valid', [1183, 791], [1183, 843], 'issue.valid']] },
    { id: 'rst', paths: [
      ['rst', 'flush.rst'], [[493, 968], [493, 1008], [1381, 1008], [1381, 673], 'valid_reg.reset']
    ], junctions: [[493, 968]] },
    { id: 'redirect', paths: [['redirect', 'flush.redirect']] },
    { id: 'block_issue', paths: [['flush.out', 'run.block']] },
    { id: 'run_issue', paths: [['run.out', [1105, 978], [1105, 888], 'issue.run']] },
    { id: 'id_fire', paths: [
      ['issue.fire', [1363, 843], 'id_fire'], [[1363, 843], [1363, 585], 'valid_reg.data'],
      [[1363, 585], [1363, 296], 'payload_reg.enable']
    ], junctions: [[1363, 843], [1363, 585]] },
    { id: 'ex_valid', paths: [
      ['valid_reg.state', 'ex_valid'], [[1612, 598], [1612, 915], [456, 915], [456, 943], [285, 943], [285, 907], 'inv_valid.in']
    ], junctions: [[1612, 598]] },
    { id: 'clk', paths: [
      ['clk', [1590, 34], [1590, 747], [1483, 747], 'valid_reg.clock'],
      [[1590, 352], [1478, 352], 'payload_reg.clock']
    ], junctions: [[1590, 352]] }
  ]
};
