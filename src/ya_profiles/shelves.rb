# Pure Ruby: loose shelves (marked "loose") - support holes in the shelf and pins in the sides.
# Values = the author's factory practice: in the shelf Ø15 × 14, centre 7 from each end, rows 69 from
# its front and rear edges (36 when the shelf is narrower than 174); in the side Ø5 × 12 at the shelf's
# mid-thickness, on the same rows. The shelf holes go in its UNDERSIDE (Yaya, Dec 26).
require_relative 'joints'

module YahyaA
  module ProFiles
    module Shelves
      RULE = {
        shelf: { dia: 15.0, depth: 14.0, from_end: 7.0 },
        pin: { dia: 5.0, depth: 12.0 },
        row: 69.0, small_row: 36.0, small_below: 174.0,
        gap: 3.0 # mm, a loose shelf may stand this far off the side
      }.freeze
      UP = 2

      module_function

      def loose?(b)
        b[:shelf].to_s == 'loose'
      end

      # => [holes, notes]
      def holes(boards, rule = RULE)
        j = Joints
        holes = []
        notes = []
        boards.select { |b| loose?(b) }.each do |s|
          if j.t_axis(s) != UP
            notes << "#{s[:name]}: marked loose shelf but does not lie flat - not drilled"
            next
          end
          found = 0
          [0, 1].each do |e| # the shelf's ends lie along x or y
            d = 1 - e        # the other horizontal axis = its depth
            [[1, s[:max][e]], [-1, s[:min][e]]].each do |sg, end_at|
              side = boards.find do |h|
                next false if h.equal?(s) || j.t_axis(h) != e || j.size(h)[e] < Joints::THIN
                face = sg > 0 ? h[:min][e] : h[:max][e]
                gap = (face - end_at) * sg
                gap >= -0.1 && gap <= rule[:gap] && j.overlap(s, h, d) > 50 &&
                  h[:min][UP] < s[:min][UP] && h[:max][UP] > s[:max][UP]
              end
              next unless side
              found += 1
              face = sg > 0 ? side[:min][e] : side[:max][e]
              depth = j.size(s)[d]
              row = depth < rule[:small_below] ? rule[:small_row] : rule[:row]
              mid = (s[:min][UP] + s[:max][UP]) / 2.0
              [s[:min][d] + row, s[:max][d] - row].each do |v|
                p = [0.0, 0.0, 0.0]
                p[e] = end_at - sg * rule[:shelf][:from_end]
                p[d] = v
                p[UP] = s[:min][UP]
                holes << { board: s[:id], what: 'shelf support', point: p, axis: UP, dir: 1,
                           dia: rule[:shelf][:dia], depth: rule[:shelf][:depth] }
                q = [0.0, 0.0, 0.0]
                q[e] = face
                q[d] = v
                q[UP] = mid
                holes << { board: side[:id], what: 'shelf pin', point: q, axis: e, dir: sg,
                           dia: rule[:pin][:dia], depth: rule[:pin][:depth] }
              end
            end
            break if found > 0
          end
          notes << "#{s[:name]}: loose shelf - no side found at #{found.zero? ? 'either end' : 'one end'}" if found < 2
        end
        [holes, notes]
      end
    end
  end
end
