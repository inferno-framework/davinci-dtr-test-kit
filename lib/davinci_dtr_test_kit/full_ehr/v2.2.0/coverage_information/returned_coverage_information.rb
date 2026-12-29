require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  # Shared by the Coverage Information group's visual inspection tests: finds the coverage-information
  # extensions on the completed QuestionnaireResponses that Inferno returned from $next-question during the
  # group's interaction, and lists their details for the tester to compare with what the DTR client shows.
  module ReturnedCoverageInformation
    include QuestionnaireHelper

    COVERAGE_INFORMATION_URL = 'http://hl7.org/fhir/us/davinci-crd/StructureDefinition/ext-coverage-information'.freeze

    def returned_coverage_information
      @returned_coverage_information ||= completed_next_question_responses.flat_map do |questionnaire_response|
        questionnaire_response.extension.select { |extension| extension.url == COVERAGE_INFORMATION_URL }
      end
    end

    # The value of the coverage-information detail (sub-extension) with the given url, such as
    # 'satisfied-pa-id'.
    def coverage_information_value(coverage_information, url)
      detail_value(coverage_information.extension.find { |detail| detail.url == url })
    end

    # A markdown list of the details with simple values in each returned coverage-information extension,
    # indented to nest under an item of the visual inspection's list of things to confirm.
    def coverage_information_details
      returned_coverage_information.flat_map do |coverage_information|
        coverage_information.extension.filter_map do |detail|
          value = detail_value(detail)
          "  - `#{detail.url}`: `#{value}`" if value.is_a?(String) && value.present?
        end
      end.join("\n")
    end

    private

    def detail_value(detail)
      value = detail&.value
      value.is_a?(FHIR::Reference) ? value.reference : value
    end

    def completed_next_question_responses
      tags = [CLIENT_NEXT_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?

      parsed_operation_bodies(load_tagged_requests(*tags)).filter_map do |request, response_body|
        next unless request.status == 200

        questionnaire_response = questionnaire_response_from_next_question_response(response_body)
        questionnaire_response if questionnaire_response&.status == 'completed'
      end
    end
  end
end
