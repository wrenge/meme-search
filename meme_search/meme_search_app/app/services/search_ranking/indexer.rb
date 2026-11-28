# frozen_string_literal: true

module SearchRanking
  class Indexer
    def initialize(configuration = Configuration.current)
      @channels = configuration.indexed_channels
      @inference = Inference.new(configuration.inference_url)
    end

    def call(image, force: false)
      failures = []
      tasks = @channels.filter_map do |channel|
        source = source_for(image, channel)
        existing = SearchRankingDocument.where(image_core_id: image.id, channel_key: channel.key)
        if source.nil?
          image.with_lock { existing.delete_all if source_for(image, channel).nil? }
          next
        end
        fingerprint = source.last
        next if !force && existing.where(fingerprint: fingerprint).exists?

        [channel, fingerprint, existing, Concurrent::Promises.future { encode(channel, source.first) }]
      rescue Inference::Error => e
        failures << e.message
        nil
      end

      tasks.each do |channel, fingerprint, existing, task|
        rows = task.value!
        image.with_lock do
          next unless source_for(image, channel)&.last == fingerprint
          next if !force && existing.where(fingerprint: fingerprint).exists?

          existing.delete_all
          SearchRankingDocument.insert_all!(rows.map do |row|
            row.merge(
              image_core_id: image.id, channel_key: channel.key, input: channel.input, fingerprint: fingerprint,
              source_description: (image.description unless channel.input == "picture")
            )
          end)
        end
      rescue Inference::Error => e
        failures << e.message
      end
      raise Inference::Error, failures.join(", ") if failures.any?
    rescue ActiveRecord::RecordNotFound
      # The meme was deleted during inference.
    end

    private

    def source_for(image, channel)
      if channel.input == "picture"
        root = MultiUserMode.media_root.realpath
        path = root.join(image.image_path.name, image.name).realpath
        unless path.to_s.start_with?(root.to_s.chomp(File::SEPARATOR) + File::SEPARATOR) && path.file?
          raise Inference::Error, "Cannot index image #{image.id} outside the media directory"
        end

        stat = path.stat
        [path, Digest::SHA256.hexdigest([path.to_s, stat.size, stat.mtime.to_r.to_s].to_json)]
      elsif (inputs = channel.inputs(image.description)).any?
        [inputs, Digest::SHA256.hexdigest(image.description)]
      end
    rescue Errno::ENOENT
      raise Inference::Error, "Cannot index missing image #{image.id}"
    end

    def encode(channel, input)
      if channel.local_embedding?
        input.map { |text| { embedding: ImageEmbedding.embed_text(text) } }
      elsif channel.input == "picture"
        [{ embedding: @inference.embed(channel, picture: input) }]
      else
        [{ token_vectors: @inference.tokens(channel, input.first) }]
      end
    end
  end
end
