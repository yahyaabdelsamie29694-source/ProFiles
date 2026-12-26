require_relative 'mpr'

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
      # Sizes by the joining board's thickness: housing depth and its centre from the cam face (A).
      #  16 mm: 12.7, A 8 - Hettich drawing 71948 (article 73456)
      #  18-19 mm: 15, A = half (factory, Yaya's choice; Hettich 13.4 / 13.7)
      #  22 mm: 15.7, A 11 - Hettich drawing 71952 (article 73458)
      RASTEX_18 = {
        name: 'Rastex 15', short: 'Rastex 15',
        sizes: [{ t: 15.5..16.5, depth: 12.7, a: 8.0 }, { t: 17.5..19.5, depth: 15.0, a: nil },
                { t: 21.5..22.5, depth: 15.7, a: 11.0 }],
        host_thickness: 17.5..30.0,
        cam: { dia: 15.0, depth: 15.0, from_end: 34.0 },
        bolt: { dia: 8.0, depth: 34.0 },
        socket: { dia: 8.0, depth: 14.5 },
        row: 69.0,
        narrow_below: 160.0,
        max_spacing: 500.0
      }.freeze

      # Minifix 15 (Häfele, housing without rim): Ø15, B = 34 from the edge; drilling depth and dim. A by
      # wood thickness ("for wood thickness from") - Häfele UK catalogue (Components directory 2014, p. 294):
      # 15: 12.0 / 7.5, 16: 12.5 / 8, 18: 13.5 / 9, 19: 14.0 / 9.5, from 23: 16.5 / 11.5, from 26: 18.0 / 13, from 29: 19.5 / 14.5. Bolt bore Ø8 × 34 and nylon socket Ø8 × 14.5, rows 69,
      # at most 500 apart: the author's factory practice (as for Rastex).
      MINIFIX_15 = {
        name: 'Minifix 15', short: 'Minifix 15',
        sizes: [{ t: 14.75..15.25, depth: 12.0, a: 7.5 }, { t: 15.75..16.25, depth: 12.5, a: 8.0 },
                { t: 17.75..18.25, depth: 13.5, a: 9.0 }, { t: 18.75..19.25, depth: 14.0, a: 9.5 },
                { t: 22.75..25.99, depth: 16.5, a: 11.5 }, { t: 26.0..28.99, depth: 18.0, a: 13.0 },
                { t: 29.0..30.0, depth: 19.5, a: 14.5 }],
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

      # { depth:, a: } for a joining board this thick, or nil when the rule has none.
      def size_for(rule, t)
        hit = rule[:sizes].find { |z| z[:t].cover?(t.round(2)) }
        hit && { depth: hit[:depth], a: hit[:a] || t / 2.0 }
      end

      def cam_depth(rule, t)
        z = size_for(rule, t)
        z && z[:depth]
      end

      def host_ok?(rule, t)
        rule[:host_thickness].cover?(t.round(1))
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
          size = size_for(rule, ta)
          unless size
            notes << "#{a[:name]} -> #{h[:name]}: #{Mpr.fmt(ta)} mm board - no #{rule[:name]} housing for this thickness, not drilled"
            next
          end
          unless host_ok?(rule, th)
            notes << "#{a[:name]} -> #{h[:name]}: #{h[:name]} is #{Mpr.fmt(th)} mm - socket depth for boards under 17.5 mm not set, not drilled"
            next
          end
          c = s > 0 ? a[:max][k] : a[:min][k]           # the guest's end = the host's face
          # Cams on the face that looks towards the host's middle (inside the cabinet); the bolt A from that face.
          hmid = (h[:min][t] + h[:max][t]) / 2.0
          up = hmid >= (a[:min][t] + a[:max][t]) / 2.0
          face = up ? a[:max][t] : a[:min][t]
          mid = up ? face - size[:a] : face + size[:a]
          cdepth = size[:depth]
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
