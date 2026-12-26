# ProFiles - production files from a SketchUp cabinet model.
# Loader: registers the extension; the code lives in ya_profiles/.
require 'sketchup.rb'
require 'extensions.rb'

module YahyaA
  module ProFiles
    PLUGIN_ID = 'ya_profiles'.freeze
    VERSION   = '0.1.0'.freeze

    unless file_loaded?(__FILE__)
      ex = SketchupExtension.new('ProFiles', File.join(PLUGIN_ID, 'main'))
      ex.description = 'Production files from your cabinet model: cut list now; ' \
                       'drilling (Rastex / Minifix-type), woodWOP MPR and G-code next. ' \
                       'Always verify the first piece on your machine.'
      ex.version   = VERSION
      ex.creator   = 'Yahya'
      ex.copyright = "#{Time.now.year}, Yahya"
      Sketchup.register_extension(ex, true)
      file_loaded(__FILE__)
    end
  end
end
