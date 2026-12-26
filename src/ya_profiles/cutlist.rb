# Pure Ruby (no SketchUp calls): boards -> grouped cut list rows -> CSV.
# A board is a Hash: { name:, dims_mm: [a, b, c], material:, edges: }
module YahyaA
  module ProFiles
    module CutList
      EDGE_KEYS = %w[L1 L2 W1 W2].freeze

      module_function

      # 0.1 mm, the shop tolerance.
      def r1(v)
        (v.to_f * 10).round / 10.0
      end

      # Longest side = L, then W, thinnest = T (grain assumed along L).
      def lwt(dims)
        d = dims.map { |v| r1(v) }.sort.reverse
        { l: d[0], w: d[1], t: d[2] }
      end

      # "L1 W2 x" -> "L1 W2" (only known keys, fixed order).
      def clean_edges(str)
        got = str.to_s.upcase.split(/[\s,;]+/)
        EDGE_KEYS.select { |k| got.include?(k) }.join(' ')
      end

      def rows(boards)
        groups = {}
        boards.each do |b|
          s = lwt(b[:dims_mm])
          row = {
            part: (b[:name].to_s.strip.empty? ? 'Part' : b[:name].to_s.strip),
            l: s[:l], w: s[:w], t: s[:t],
            material: (b[:material].to_s.strip.empty? ? '(no material)' : b[:material].to_s.strip),
            edges: clean_edges(b[:edges])
          }
          key = row.values_at(:part, :l, :w, :t, :material, :edges)
          (groups[key] ||= row.merge(qty: 0))[:qty] += 1
        end
        groups.values.sort_by { |r| [r[:material], -r[:t], -r[:l], -r[:w], r[:part]] }
      end

      def fmt(v)
        v == v.to_i ? v.to_i.to_s : format('%.1f', v)
      end

      def csv_cell(s)
        s = s.to_s
        s =~ /[",\n]/ ? "\"#{s.gsub('"', '""')}\"" : s
      end

      def to_csv(rows)
        out = ["Part,L (mm),W (mm),T (mm),Qty,Material,Edge band"]
        rows.each do |r|
          out << [r[:part], fmt(r[:l]), fmt(r[:w]), fmt(r[:t]), r[:qty], r[:material], r[:edges]]
                 .map { |c| csv_cell(c) }.join(',')
        end
        out.join("\r\n") + "\r\n"
      end
    end
  end
end
