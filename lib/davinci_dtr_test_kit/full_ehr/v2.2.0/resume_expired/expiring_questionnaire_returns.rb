require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  # The $questionnaire-package requests of one of the Resume an Expired Questionnaire scenario's two
  # request waits, and the Questionnaires Inferno returned to them.
  module ExpiringQuestionnaireReturns
    include QuestionnaireHelper

    def wait_requests(sub_workflow_tag)
      tags = [QUESTIONNAIRE_PACKAGE_TAG, config.options[:dtr_workflow_tag], sub_workflow_tag].compact
      load_tagged_requests(*tags)
    end

    def returned_questionnaires(requests)
      parsed_operation_bodies(requests)
        .select { |_request, parameters| parameters.is_a?(FHIR::Parameters) }
        .flat_map { |_request, parameters| questionnaires_from_questionnaire_package_output_parameters(parameters) }
    end
  end
end
