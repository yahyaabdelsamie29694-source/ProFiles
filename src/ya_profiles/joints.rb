# Pure Ruby (no SketchUp calls): finds the butt joints between boxes and
# places the Rastex 15 holes. All sizes in mm, world axes 0 = x, 1 = y, 2 = z.
#
# A board is a Hash: { id:, name:, min: [x, y, z], max: [x, y, z] } (axis-aligned box).
# A hole is a Hash: { board:, what:, point: [x, y, z] (centre of its mouth),
#                     axis:, dir: +1 / -1 (direction INTO the board), dia:, depth: }
module YahyaA
  module ProFiles
    module Joints
      # Rastex 15 for 18 mm boards.
      #  - cam Ø15, 34 from the end, centre at mid-thickness (9): Hettich drawing 13957 (2D DXF).
      #  - cam depth 15, bolt Ø8 × 34, nylon socket Ø8 × 14.5, rows 69 from the edges,
      #    one connector under 160, at most 500 apart: Yaya's factory practice (Hettich: depth 13.4).
      RASTEX_18 = {
        name: 'Rastex 15 - 18 mm', short: 'Rastex 15',
        thickness: 17.5..19.5,
        cam: { dia: 15.0, depth: 15.0, from_end: 34.0 },
        bolt: { dia: 8.0, depth: 34.0 },
        socket: { dia: 8.0, depth: 14.5 },
        row: 69.0,
        narrow_below: 160.0,
        max_spacing: 500.0
      }.freeze

      # Minifix 15 (Häfele, housing without rim): Ø15, B = 34 from the edge, dim. A = half the thickness,
      # drilling depth by wood thickness - Häfele UK catalogue (Components directory 2014, p. 294):
      # 18 mm: 13.5 (+0.5), 19 mm: 14.0 (+0.5). Bolt bore Ø8 × 34 and nylon socket Ø8 × 14.5, rows 69,
      # at most 500 apart: the author's factory practice (as for Rastex).
      MINIFIX_15 = {
        name: 'Minifix 15', short: 'Minifix 15',
        cam_depths: { 18.0 => 13.5, 19.0 => 14.0 },
        host_thickness: 17.5..30.0,
        cam: { dia: 15.0, depth: nil, from_end: 34.0 },
        bolt: { dia: 8.0, depth: 34.0 },
        socket: { dia: 8.0, depth: 14.5 },
        row: 69.0,
        narrow_below: 160.0,
        max_spacing: 500.0
      }.freeze

      TOL = 0.1          # mm, contact tolerance
      MIN_CONTACT = 20.0 # mm, shorter contacts are not joints
      THIN = 10.0        # mm, thinner boards (backs, glass) take no connector

      RULES = { 'Rastex 15' => RASTEX_18, 'Minifix 15' => MINIFIX_15 }.freeze

      module_function

      # Housing depth for a joining board this thick, or nil when the rule has none.
      def cam_depth(rule, t)
        if rule[:cam_depths]
          hit = rule[:cam_depths].find { |k, _| (k - t).abs <= 0.25 }
          hit && hit[1]
        elsif rule[:thickness].cover?(t.round(1))
          rule[:cam][:depth]
        end
      end

      def host_ok?(rule, t)
        (rule[:host_thickness] || rule[:thickness]).cover?(t.round(1))
      end

      def size(b)
        Array.new(3) { |i| b[:max][i] - b[:min][i] }
      end

      def t_axis(b)
        s = size(b)
        s.index(s.min)
      end

      def overlap(a, b, i)
        [a[:max][i], b[:max][i]].min - [a[:min][i], b[:min][i]].max
      end

      def lo_hi(a, b, i)
        [[a[:min][i], b[:min][i]].max, [a[:max][i], b[:max][i]].min]
      end

      # Connector positions along a joint from lo to hi.
      def positions(lo, hi, rule)
        span = hi - lo
        return [lo + span / 2.0] if span < rule[:narrow_below]
        first = lo + rule[:row]
        last = hi - rule[:row]
        d = last - first
        n = rule[:max_spacing].to_f > 0 && d > rule[:max_spacing] ? (d / rule[:max_spacing]).ceil + 1 : 2
        Array.new(n) { |i| first + d * i / (n - 1) }
      end

      # Every place where the END or EDGE of one board (guest) sits on the FACE of another (host).
      def find(boards)
        out = []
        boards.combination(2).each do |p, q|
          [[p, q], [q, p]].each do |a, h|
            next if a[:shelf].to_s == 'loose' # loose shelves stand on pins (shelves.rb)
            k = t_axis(h)
            t = t_axis(a)
            next if t == k
            s = if (a[:max][k] - h[:min][k]).abs <= TOL then 1
                elsif (a[:min][k] - h[:max][k]).abs <= TOL then -1
                end
            next unless s
            e = ([0, 1, 2] - [k, t]).first
            next if overlap(a, h, t) < size(a)[t] - TOL # the whole thickness must sit on the face
            next if overlap(a, h, e) < MIN_CONTACT
            out << { guest: a, host: h, k: k, s: s, t: t, e: e }
          end
        end
        out
      end

      def pt(k, vk, t, vt, e, ve)
        p = [0.0, 0.0, 0.0]
        p[k] = vk
        p[t] = vt
        p[e] = ve
        p
      end

      # Holes for every joint; joints the rule cannot take come back as notes.
      def holes(boards, rule = RASTEX_18)
        holes = []
        notes = []
        find(boards).each do |j|
          a = j[:guest]
          h = j[:host]
          k, s, t, e = j.values_at(:k, :s, :t, :e)
          ta = size(a)[t]
          th = size(h)[k]
          next if ta < THIN || th < THIN
          cdepth = cam_depth(rule, ta)
          unless cdepth && host_ok?(rule, th)
            notes << "#{a[:name]} -> #{h[:name]}: #{ta.round(1)} / #{th.round(1)} mm - no #{rule[:name]} rule for this thickness, not drilled"
            next
          end
          c = s > 0 ? a[:max][k] : a[:min][k]           # the guest's end = the host's face
          mid = (a[:min][t] + a[:max][t]) / 2.0
          # Cams on the face that looks towards the host's middle (inside the cabinet).
          hmid = (h[:min][t] + h[:max][t]) / 2.0
          up = hmid >= mid
          face = up ? a[:max][t] : a[:min][t]
          lo, hi = lo_hi(a, h, e)
          positions(lo, hi, rule).each do |v|
            holes << { board: a[:id], what: 'cam', point: pt(k, c - s * rule[:cam][:from_end], t, face, e, v),
                       axis: t, dir: up ? -1 : 1, dia: rule[:cam][:dia], depth: cdepth }
            holes << { board: a[:id], what: 'bolt', point: pt(k, c, t, mid, e, v),
                       axis: k, dir: -s, dia: rule[:bolt][:dia], depth: rule[:bolt][:depth] }
            holes << { board: h[:id], what: 'socket', point: pt(k, c, t, mid, e, v),
                       axis: k, dir: s, dia: rule[:socket][:dia], depth: rule[:socket][:depth] }
          end
        end
        [holes, notes]
      end
    end
  end
end
