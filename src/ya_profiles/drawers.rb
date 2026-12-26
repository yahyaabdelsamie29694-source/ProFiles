# Pure Ruby: drawer runners. A board marked "drawer box side" gets its runner
# holes in the carcase side next to it. Values = the author's factory practice
# (one runner type): Ø5 × 13 at 37 and 261 from the carcase side's front edge,
# 22 above the bottom of the drawer box side.
require_relative 'joints'

module YahyaA
  module ProFiles
    module Drawers
      RULE = { from_front: [37.0, 261.0], height: 22.0, dia: 5.0, depth: 13.0, max_gap: 30.0 }.freeze
      UP = 2

      module_function

      def box_side?(b)
        b[:drawer].to_s == 'side'
      end

      # => [holes, notes]
      def holes(boards, rule = RULE)
        j = Joints
        holes = []
        notes = []
        boards.select { |b| box_side?(b) }.each do |s|
          e = j.t_axis(s)
          if e == UP
            notes << "#{s[:name]}: marked drawer box side but lies flat - no runner holes"
            next
          end
          d = 1 - e # depth axis
          best = nil
          boards.each do |h|
            next if h.equal?(s) || box_side?(h) || j.t_axis(h) != e || j.size(h)[e] < Joints::THIN
            next unless j.overlap(s, h, d) > 100 && h[:min][UP] <= s[:min][UP] && h[:max][UP] >= s[:min][UP] + rule[:height]
            [[1, h[:min][e] - s[:max][e]], [-1, s[:min][e] - h[:max][e]]].each do |sg, gap|
              next unless gap >= -0.1 && gap <= rule[:max_gap]
              best = [h, sg, gap] if best.nil? || gap < best[2]
            end
          end
          unless best
            notes << "#{s[:name]}: no carcase side within #{Mpr.fmt(rule[:max_gap])} mm - no runner holes"
            next
          end
          h, sg, = best
          front_gap = (s[:min][d] - h[:min][d]).abs
          rear_gap = (h[:max][d] - s[:max][d]).abs
          front_at_min = front_gap <= rear_gap
          front = front_at_min ? h[:min][d] : h[:max][d]
          inward = front_at_min ? 1 : -1
          face = sg > 0 ? h[:min][e] : h[:max][e]
          rule[:from_front].each do |f|
            if f > j.size(h)[d]
              notes << "#{h[:name]}: runner hole at #{Mpr.fmt(f)} is past the side's depth - not drilled"
              next
            end
            p = [0.0, 0.0, 0.0]
            p[e] = face
            p[d] = front + inward * f
            p[UP] = s[:min][UP] + rule[:height]
            holes << { board: h[:id], what: 'runner', point: p, axis: e, dir: sg, dia: rule[:dia], depth: rule[:depth] }
          end
        end
        [holes, notes]
      end
    end
  end
end
