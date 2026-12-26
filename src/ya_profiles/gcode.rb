# Pure Ruby: vertical holes -> G-code for a 3-axis router (G81 drilling cycle).
# X0 Y0 = the board's corner as in its MPR program, Z0 = the TOP of the board.
# Every machine is different: the settings are the user's, and a dry run comes first.
# Horizontal holes cannot be drilled on a 3-axis router: they are listed, not written.
module YahyaA
  module ProFiles
    module Gcode
      DEFAULTS = { tools: {}, safe_z: 20.0, r_plane: 5.0, feed: 1500, rpm: 6000, tool_change: true }.freeze

      module_function

      def n(v)
        Mpr.fmt(v)
      end

      # "35=4, 15=1, 8=2, 5=3" -> { 35.0 => 4, ... }
      def parse_tools(s)
        s.to_s.split(/[,;\s]+/).each_with_object({}) do |pair, h|
          d, t = pair.split('=')
          h[d.to_f] = t.to_i if d && t && d.to_f > 0 && t.to_i > 0
        end
      end

      # vert: [{x:, y:, dia:, depth:}] -> [text, missing diameters]
      def text(name, vert, settings = DEFAULTS)
        s = DEFAULTS.merge(settings)
        lines = ["(ProFiles - #{name})", '(X0 Y0 = board corner as in the MPR, Z0 = TOP of the board - DRY RUN FIRST)',
                 'G21 G90 G17', "G0 Z#{n(s[:safe_z])}"]
        missing = []
        vert.group_by { |h| h[:dia] }.sort.each do |dia, hs|
          tool = s[:tools][dia.to_f]
          missing << dia unless tool
          lines << "(drill D#{n(dia)})"
          lines << (tool ? "T#{tool} M6" : "(NO TOOL SET FOR D#{n(dia)} - set it before running)") if s[:tool_change]
          lines << "S#{s[:rpm]} M3"
          hs.group_by { |h| h[:depth] }.each do |depth, g|
            g.sort_by { |h| [h[:x], h[:y]] }.each_with_index do |h, i|
              lines << (i.zero? ? "G81 X#{n(h[:x])} Y#{n(h[:y])} Z-#{n(depth)} R#{n(s[:r_plane])} F#{s[:feed]}"
                                : "X#{n(h[:x])} Y#{n(h[:y])}")
            end
            lines << 'G80'
          end
          lines << "G0 Z#{n(s[:safe_z])}"
          lines << 'M5'
        end
        lines.concat(['M30', '%'])
        [lines.join("\r\n") + "\r\n", missing]
      end
    end
  end
end
