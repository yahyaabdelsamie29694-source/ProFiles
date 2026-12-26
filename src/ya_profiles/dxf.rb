# Pure Ruby: a board's program holes -> a plain 2D DXF (R12, mm), for any CAM
# that reads drilling from layers. Layers:
#   OUTLINE                          the board, X = length, Y = width
#   DRILL_V_D<Ø>_T<depth>            vertical holes (circles)
#   DRILL_H_<side>_D<Ø>_T<depth>_Z<z> horizontal holes (a line from the edge, as long as the depth)
module YahyaA
  module ProFiles
    module Dxf
      module_function

      def n(v)
        Mpr.fmt(v)
      end

      def ent(type, layer, pairs)
        (['0', type, '8', layer] + pairs.flat_map { |c, v| [c.to_s, v.to_s] })
      end

      # vert: [{x:, y:, dia:, depth:}], horiz: [{bm:, x:, y:, z:, dia:, depth:}]
      def text(l, w, vert, horiz)
        e = []
        [[0, 0, l, 0], [l, 0, l, w], [l, w, 0, w], [0, w, 0, 0]].each do |x1, y1, x2, y2|
          e.concat(ent('LINE', 'OUTLINE', [[10, n(x1)], [20, n(y1)], [30, 0], [11, n(x2)], [21, n(y2)], [31, 0]]))
        end
        vert.each do |h|
          e.concat(ent('CIRCLE', "DRILL_V_D#{n(h[:dia])}_T#{n(h[:depth])}",
                       [[10, n(h[:x])], [20, n(h[:y])], [30, 0], [40, n(h[:dia] / 2.0)]]))
        end
        horiz.each do |h|
          dx, dy = { 'XP' => [1, 0], 'XM' => [-1, 0], 'YP' => [0, 1], 'YM' => [0, -1] }.fetch(h[:bm])
          e.concat(ent('LINE', "DRILL_H_#{h[:bm]}_D#{n(h[:dia])}_T#{n(h[:depth])}_Z#{n(h[:z])}",
                       [[10, n(h[:x])], [20, n(h[:y])], [30, 0],
                        [11, n(h[:x] + dx * h[:depth])], [21, n(h[:y] + dy * h[:depth])], [31, 0]]))
        end
        (['0', 'SECTION', '2', 'ENTITIES'] + e + ['0', 'ENDSEC', '0', 'EOF']).join("\r\n") + "\r\n"
      end
    end
  end
end
