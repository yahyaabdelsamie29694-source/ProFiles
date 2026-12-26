require 'sketchup.rb'
require_relative 'cutlist'
require_relative 'collect'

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
