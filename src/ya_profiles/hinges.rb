# Pure Ruby: concealed hinges on doors marked "hinge left / right".
# Values = the author's factory practice (Blum-style 110°): cup Ø35 × 13,
# centre 21.5 from the hinge edge, 100 from the door's ends, at most 700 apart;
# mounting plate 2 × Ø5 × 13, 37 from the side's front edge, 32 apart.
# Only overlay doors (the door in front of the carcase) are drilled.
require_relative 'joints'

module YahyaA
  module ProFiles
    module Hinges
      RULE = {
        cup: { dia: 35.0, depth: 13.0, from_edge: 21.5 },
        from_end: 100.0, max_spacing: 700.0,
        plate: { dia: 5.0, depth: 13.0, from_front: 37.0, spacing: 32.0 }
      }.freeze
      UP = 2 # z is up in SketchUp

      module_function

      def cross(a, b)
        [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]
      end

      def unit(axis, sign)
        v = [0, 0, 0]
        v[axis] = sign
        v
      end

      def rows(lo, hi, rule)
        first = lo + rule[:from_end]
        last = hi - rule[:from_end]
        d = last - first
        return [(lo + hi) / 2.0] if d <= 0
        n = d > rule[:max_spacing] ? (d / rule[:max_spacing]).ceil + 1 : 2
        Array.new(n) { |i| first + d * i / (n - 1) }
      end

      # => [holes, notes]
      def holes(boards, rule = RULE)
        holes = []
        notes = []
        boards.each do |d|
          side_name = d[:hinge].to_s.downcase
          next unless %w[left right].include?(side_name)
          j = Joints
          k = j.t_axis(d)
          if k == UP
            notes << "#{d[:name]}: lies flat - hinges not drilled"
            next
          end
          wa = ([0, 1, 2] - [k, UP]).first
          sides = boards.reject { |s| s.equal?(d) || j.size(s)[j.t_axis(s)] < Joints::THIN }
                        .select { |s| j.t_axis(s) == wa && j.overlap(d, s, UP) > 100 }
          back = nil
          cand = []
          [1, -1].each do |b|
            face = b > 0 ? d[:max][k] : d[:min][k]
            c = sides.select do |s|
              front = b > 0 ? s[:min][k] : s[:max][k]
              (front - face) * b >= -0.1 && (front - face) * b <= 5.0 &&
                s[:max][wa] > d[:min][wa] && s[:min][wa] < d[:max][wa]
            end
            next if c.empty?
            back = b
            cand = c
            break
          end
          unless back
            notes << "#{d[:name]}: no side panel found right behind the door (only overlay doors) - hinges not drilled"
            next
          end
          right = cross(unit(k, back), unit(UP, 1))[wa] # +1 / -1: where the viewer's right is along wa
          hinge_at_max = (side_name == 'right') == (right > 0)
          edge = hinge_at_max ? d[:max][wa] : d[:min][wa]
          inward = hinge_at_max ? -1 : 1
          side = cand.min_by { |s| ((s[:min][wa] + s[:max][wa]) / 2.0 - edge).abs }
          inner_at_max = (side[:min][wa] + side[:max][wa]) / 2.0 < (d[:min][wa] + d[:max][wa]) / 2.0
          inner = inner_at_max ? side[:max][wa] : side[:min][wa]
          front = back > 0 ? side[:min][k] : side[:max][k]
          dface = back > 0 ? d[:max][k] : d[:min][k]
          lo = [d[:min][UP], side[:min][UP]].max
          hi = [d[:max][UP], side[:max][UP]].min
          rows(d[:min][UP], d[:max][UP], rule).each do |z|
            unless z.between?(lo + rule[:plate][:spacing], hi - rule[:plate][:spacing])
              notes << "#{d[:name]}: hinge at #{z.round(1)} is off the side panel - not drilled"
              next
            end
            p = [0.0, 0.0, 0.0]
            p[k] = dface
            p[wa] = edge + inward * rule[:cup][:from_edge]
            p[UP] = z
            holes << { board: d[:id], what: 'hinge cup', point: p, axis: k, dir: -back,
                       dia: rule[:cup][:dia], depth: rule[:cup][:depth] }
            [-1, 1].each do |sgn|
              q = [0.0, 0.0, 0.0]
              q[wa] = inner
              q[k] = front + back * rule[:plate][:from_front]
              q[UP] = z + sgn * rule[:plate][:spacing] / 2.0
              holes << { board: side[:id], what: 'hinge plate', point: q, axis: wa, dir: inner_at_max ? -1 : 1,
                         dia: rule[:plate][:dia], depth: rule[:plate][:depth] }
            end
          end
        end
        [holes, notes]
      end
    end
  end
end
