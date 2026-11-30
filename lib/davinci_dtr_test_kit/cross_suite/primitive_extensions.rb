# frozen_string_literal: true

module DaVinciDTRTestKit
  # Puts back the extensions on primitive values (the JSON members that start with "_", such as "_text" with
  # rendering-xhtml) that a pasted response template carried and the FHIR models drop when the template is parsed
  # (issue 152). Only where the response still has the primitive itself, and only members it lacks: nothing the
  # response says is changed.
  module PrimitiveExtensions
    # Keys that tell one element of a list from another, in the order they are tried.
    MATCH_KEYS = %w[fullUrl linkId url name id].freeze

    module_function

    # @param response [Hash] the response as it goes out, as JSON
    # @param template [Hash] the template as the tester gave it, as JSON
    # @return [Hash] the response, with the template's primitive extensions put back
    def restore(response, template)
      restore_node(response, template)
      response
    end

    def restore_node(response, template)
      case response
      when Hash
        restore_hash(response, template) if template.is_a?(Hash)
      when Array
        restore_array(response, template) if template.is_a?(Array)
      end
    end

    def restore_hash(response, template)
      template.each do |key, value|
        next unless key.start_with?('_')
        next if response.key?(key) || !response.key?(key.delete_prefix('_'))

        response[key] = deep_copy(value)
      end
      response.each do |key, value|
        restore_node(value, template[key]) unless key.start_with?('_')
      end
    end

    def restore_array(response, template)
      response.each_with_index do |element, index|
        restore_node(element, counterpart(element, index, response, template))
      end
    end

    # The template's element a response's element came from: the one with the same identifying key, or, when the
    # lists are as long as each other and nothing identifies them, the one at the same place.
    def counterpart(element, index, response, template)
      if element.is_a?(Hash)
        key = MATCH_KEYS.find { |match| element[match].is_a?(String) }
        return template.find { |candidate| candidate.is_a?(Hash) && candidate[key] == element[key] } if key

        resource_id = element.dig('resource', 'id')
        if resource_id
          return template.find do |candidate|
            candidate.is_a?(Hash) && candidate.dig('resource', 'id') == resource_id &&
              candidate.dig('resource', 'resourceType') == element.dig('resource', 'resourceType')
          end
        end
      end
      template[index] if template.length == response.length
    end

    def deep_copy(value)
      JSON.parse(value.to_json)
    end
  end
end
