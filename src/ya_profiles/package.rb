# Pure Ruby: boards -> every production file, as { 'path/inside/folder' => content }.
require_relative 'cutlist'
require_relative 'joints'
require_relative 'hinges'
require_relative 'shelves'
require_relative 'drawers'
require_relative 'mpr'
require_relative 'dxf'
require_relative 'gcode'
require_relative 'xlsx'

module YahyaA
  module ProFiles
    module Package
      SIDE_LEN = { 'L1' => :l, 'L2' => :l, 'W1' => :w, 'W2' => :w }.freeze

      module_function

      def safe(s)
        s.to_s.gsub(/[^0-9A-Za-z_\-]+/, '_').gsub(/_+/, '_').sub(/\A_/, '').sub(/_\z/, '')
      end

      def h(s)
        s.to_s.gsub('&', '&amp;').gsub('<', '&lt;').gsub('>', '&gt;')
      end

      # Net edge band per material, metres (no trim allowance).
      def edge_band(rows)
        rows.each_with_object(Hash.new(0.0)) do |r, acc|
          mm = r[:edges].split.sum { |e| r[SIDE_LEN.fetch(e)] } * r[:qty]
          acc[r[:material]] += mm / 1000.0 if mm > 0
        end
      end

      def labels_html(title, items)
        cards = items.map do |it|
          "<div class=l><b>#{h(it[:name])}</b><span>#{h(it[:size])}</span><span>#{h(it[:material])}</span>" \
            "<span>Edge: #{h(it[:edges].empty? ? '-' : it[:edges])}</span><span class=p>#{h(it[:program] || 'no drilling')}</span>" \
            "<i>#{h(title)}</i></div>"
        end
        <<~HTML
          <!DOCTYPE html><html><head><meta charset="utf-8"><title>#{h(title)} - labels</title><style>
          body{font-family:Arial,sans-serif;margin:8mm}.g{display:flex;flex-wrap:wrap;gap:3mm}
          .l{width:62mm;height:34mm;border:1px solid #000;padding:2mm;box-sizing:border-box;display:flex;flex-direction:column;font-size:10pt;page-break-inside:avoid}
          .l b{font-size:12pt}.l .p{font-family:monospace;font-size:8.5pt;margin-top:auto}.l i{font-size:7pt;color:#555}
          @media print{button{display:none}}</style></head><body>
          <button onclick="print()">Print</button><div class=g>#{cards.join}</div></body></html>
        HTML
      end

      # boards: Hashes from Collect (id, name, dims_mm, material, edges, min, max, square, hinge)
      def build(boards, title: 'cut list', gcode: Gcode::DEFAULTS, connector: 'Rastex 15')
        rule = Joints::RULES.fetch(connector)
        files = {}
        notes = []
        square, skew = boards.partition { |b| b[:square] != false }
        skew.each { |b| notes << "#{b[:name]}: not square to the axes - not drilled" }
        jh, jn = Joints.holes(square, rule)
        hh, hn = Hinges.holes(square)
        sh, sn = Shelves.holes(square)
        dh, dn = Drawers.holes(square)
        holes = jh + hh + sh + dh
        notes.concat(jn).concat(hn).concat(sn).concat(dn)

        rows = CutList.rows(boards)
        files["#{title} - cut list.csv"] = CutList.to_csv(rows)
        count = ->(what) { holes.count { |x| x[:what] == what } }
        band = edge_band(rows)
        files["#{title} - cut list.xlsx"] = Xlsx.build([
          ['Cut list', [['Part', 'L (mm)', 'W (mm)', 'T (mm)', 'Qty', 'Material', 'Edge band']] +
                       rows.map { |r| [r[:part], r[:l], r[:w], r[:t], r[:qty], r[:material], r[:edges]] }],
          ['Edge band', [['Material', 'Net length (m)', 'Note']] +
                        band.map { |m, v| [m, (v * 100).round / 100.0, 'net - add your trim allowance'] }],
          ['Hardware', [['Item', 'Qty']] +
                       [["#{rule[:short]} housing", count.('cam')], ["Bolt (#{rule[:short]})", count.('bolt')], ['Nylon socket', count.('socket')],
                        ['Concealed hinge', count.('hinge cup')], ['Mounting plate', count.('hinge plate') / 2],
                        ['Shelf support', count.('shelf support')], ['Drawer runner (pair)', count.('runner') / (2 * Drawers::RULE[:from_front].size)]]
                         .reject { |_, q| q.zero? }]
        ])

        program_of = {}
        seen = {}
        square.each do |b|
          own = holes.select { |x| x[:board] == b[:id] }
          next if own.empty?
          s = CutList.lwt(b[:dims_mm])
          base = safe("#{b[:name].to_s.strip.empty? ? 'Part' : b[:name]}_#{CutList.fmt(s[:l])}x#{CutList.fmt(s[:w])}x#{CutList.fmt(s[:t])}")
          prog = Mpr.programs(b, own, name: base, material: b[:material])
          name = base
          i = 1
          while seen.key?(name) && seen[name] != prog['A']
            i += 1
            name = "#{base}_#{i}"
          end
          program_of[b[:id]] = name + (prog['B'] ? ' + _B' : '')
          next if seen.key?(name)
          seen[name] = prog['A']
          o = Mpr.ops(b, own)
          f = o[:f]
          files["MPR/#{name}.mpr"] = prog['A']
          files["DXF/#{name}.dxf"] = Dxf.text(f[:l], f[:w], o[:a], o[:h])
          g, miss = Gcode.text(name, o[:a], gcode)
          files["GCODE/#{name}.nc"] = g unless o[:a].empty?
          if prog['B']
            files["MPR/#{name}_B.mpr"] = prog['B']
            files["DXF/#{name}_B.dxf"] = Dxf.text(f[:l], f[:w], o[:b], [])
            gb, missb = Gcode.text("#{name}_B", o[:b], gcode)
            files["GCODE/#{name}_B.nc"] = gb
            miss += missb
          end
          notes << "#{name}: #{o[:h].size} horizontal hole(s) - not in the G-code (3-axis router)" unless o[:h].empty?
          notes << "#{name}: G-code has no tool for D#{miss.uniq.map { |d| Mpr.fmt(d) }.join(', D')}" unless miss.empty?
        end

        files["#{title} - labels.html"] = labels_html(title, boards.map do |b|
          s = CutList.lwt(b[:dims_mm])
          { name: b[:name].to_s.strip.empty? ? 'Part' : b[:name], size: "#{CutList.fmt(s[:l])} x #{CutList.fmt(s[:w])} x #{CutList.fmt(s[:t])}",
            material: b[:material].to_s, edges: CutList.clean_edges(b[:edges]), program: program_of[b[:id]] }
        end)
        files['NOTES.txt'] = ([
          "ProFiles #{defined?(VERSION) ? VERSION : ''} - #{title}",
          'VERIFY THE FIRST PIECE ON YOUR MACHINE.',
          connector == 'Minifix 15' ? 'Minifix 15: housing 15 at 34 from the end, depth / A by thickness (Hafele: 15 12.0, 16 12.5, 18 13.5, 19 14.0, 23+ 16.5, 26+ 18.0, 29+ 19.5);' : 'Rastex 15: housing 15 at 34 from the end, depth / A by thickness (16 12.7 A 8 Hettich, 18-19 15 A half factory, 22 15.7 A 11 Hettich);',
          '  bolt 8 x 34 at A from the cam face, socket 8 x 14.5 (sockets only in boards from 17.5 mm), rows 69, max 500 apart.',
          'Hinges (doors marked left / right, overlay only): cup 35 x 13 at 21.5 from the edge, 100 from the ends, max 700 apart;',
          '  plate 2 x 5 x 13, 37 from the side front edge, 32 apart. Check against your hinge catalogue.',
          'Loose shelves (marked): 15 x 14 in the underside, 7 from each end, rows 69 (36 under 174 deep); pins 5 x 12 in the sides at mid-thickness.',
          'Drawer runners (box sides marked): 5 x 13 in the carcase side at 37 and 261 from its front, 22 above the box side bottom - ONE runner type, check yours.',
          '  Front = the end of the carcase side the drawer box is nearer to.',
          'MPR: woodWOP picks the tools. DXF: drilling on layers (see README). G-code: Z0 = top of the board, set your tools, dry run first.',
          ''
        ] + (notes.empty? ? ['Nothing left out.'] : notes)).join("\r\n") + "\r\n"
        { files: files, notes: notes, holes: holes.size, programs: seen.size }
      end
    end
  end
end
