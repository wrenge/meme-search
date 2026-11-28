# frozen_string_literal: true

module SearchRanking
  class Lexical
    K1 = 1.2
    B = 0.75

    def rank(query, descriptions, channel)
      terms = tokenize(query).uniq.sort
      return [] if terms.empty?

      documents = descriptions.to_h do |id, description|
        tokens = channel.inputs(description).flat_map { |text| tokenize(text) }
        [id, [tokens.length, tokens.tally]]
      end
      total = documents.size
      length = documents.values.sum(&:first)
      return [] if length.zero?

      average = length.to_f / total
      weights = terms.to_h do |term|
        frequency = documents.count { |_, (_, counts)| counts.key?(term) }
        [term, Math.log(1 + (total - frequency + 0.5) / (frequency + 0.5))]
      end
      documents.filter_map do |id, (size, counts)|
        normalization = K1 * (1 - B + B * size / average)
        score = weights.sum do |term, weight|
          count = counts.fetch(term, 0)
          weight * count * (K1 + 1) / (count + normalization)
        end
        [id, score] if score.positive?
      end.sort_by { |id, score| [-score, id] }.map(&:first)
    end

    private

    def tokenize(text)
      text.unicode_normalize(:nfkc).downcase.tr("ё", "е").scan(/[\p{L}\p{N}]+/)
    end
  end
end
