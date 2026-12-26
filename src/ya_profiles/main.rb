require 'sketchup.rb'
require_relative 'cutlist'
require_relative 'collect'
require_relative 'joints'
require_relative 'mpr'

module YahyaA
  module ProFiles
    module_function

    def scope_entities(model)
      sel = model.selection.to_a.select { |e| Collect.container?(e) }
      sel.empty? ? model.active_entities : sel
    end

    def export_cut_list
      model = Sketchup.active_model
      boards = Collect.boards(scope_entities(model))
      if boards.empty?
        UI.messagebox('No boards found. Make every board a Group or Component.')
        return
      end
      rows = CutList.rows(boards)
      name = File.basename(model.path.to_s, '.skp')
      name = 'cut list' if name.empty?
      path = UI.savepanel('Save cut list', '', "#{name} - cut list.csv")
      return unless path
      File.write(path, CutList.to_csv(rows))
      UI.messagebox("Cut list saved: #{rows.size} lines, #{boards.size} boards.\n" \
                    "L = longest side (grain assumed along L) - check before cutting.")
    end

    def file_safe(s)
      s.to_s.gsub(/[^0-9A-Za-z_\-]+/, '_').gsub(/_+/, '_').sub(/\A_/, '').sub(/_\z/, '')
    end

    # Rastex 15 drilling -> one MPR per board (+ _B when face B is drilled),
    # identical boards share one program; NOTES.txt lists what was not drilled.
    def export_drilling
      model = Sketchup.active_model
      all = Collect.boards(scope_entities(model))
      return UI.messagebox('No boards found. Make every board a Group or Component.') if all.empty?
      square, skew = all.partition { |b| b[:square] }
      holes, notes = Joints.holes(square)
      skew.each { |b| notes << "#{b[:name]}: not square to the axes - not drilled" }
      dir = UI.select_directory(title: 'Folder for the MPR files')
      return unless dir
      files = {}
      square.each do |b|
        own = holes.select { |h| h[:board] == b[:id] }
        next if own.empty?
        s = CutList.lwt(b[:dims_mm])
        base = file_safe("#{b[:name].to_s.strip.empty? ? 'Part' : b[:name]}_#{CutList.fmt(s[:l])}x#{CutList.fmt(s[:w])}x#{CutList.fmt(s[:t])}")
        prog = Mpr.programs(b, own, name: base, material: b[:material])
        name = base
        n = 1
        while files.key?("#{name}.mpr") && files["#{name}.mpr"] != prog['A']
          n += 1
          name = "#{base}_#{n}"
        end
        files["#{name}.mpr"] = prog['A']
        files["#{name}_B.mpr"] = prog['B'] if prog['B']
      end
      files.each { |f, txt| File.binwrite(File.join(dir, f), txt) }
      File.write(File.join(dir, 'NOTES.txt'),
                 (["ProFiles #{VERSION} - #{Joints::RASTEX_18[:name]}",
                   'Cam 15 x 15 at 34 from the end, bolt 8 x 34 mid-thickness, socket 8 x 14.5, rows 69 from the edges, max 500 apart.',
                   'VERIFY THE FIRST PIECE ON YOUR MACHINE. Tools are chosen by woodWOP (no tool list written).', ''] +
                  (notes.empty? ? ['Nothing left out.'] : notes)).join("\r\n") + "\r\n")
      UI.messagebox("#{files.size} MPR files saved (#{holes.size} holes).\n" \
                    "#{notes.size} note(s) - see NOTES.txt.\nVerify the first piece on your machine.")
    end

    # Right-click a board -> "ProFiles: Edge band..." (one Undo step).
    def set_edge_band
      model = Sketchup.active_model
      items = model.selection.to_a.select { |e| Collect.container?(e) }
      return UI.messagebox('Select one or more boards first.') if items.empty?
      cur = items.first.get_attribute(Collect::DICT, 'edges', '')
      res = UI.inputbox(['Edge band sides (L1 L2 W1 W2)'], [cur], 'ProFiles - Edge band')
      return unless res
      edges = CutList.clean_edges(res[0])
      model.start_operation('ProFiles: Edge band', true)
      items.each { |e| e.set_attribute(Collect::DICT, 'edges', edges) }
      model.commit_operation
    end

    unless file_loaded?(__FILE__)
      menu = UI.menu('Extensions').add_submenu('ProFiles')
      menu.add_item('Export cut list (CSV)...') { export_cut_list }
      menu.add_item('Export drilling - Rastex 15 (MPR)...') { export_drilling }
      menu.add_item('Edge band for selected boards...') { set_edge_band }
      UI.add_context_menu_handler do |ctx|
        if Sketchup.active_model.selection.any? { |e| Collect.container?(e) }
          ctx.add_item('ProFiles: Edge band...') { set_edge_band }
        end
      end
      file_loaded(__FILE__)
    end
  end
end
