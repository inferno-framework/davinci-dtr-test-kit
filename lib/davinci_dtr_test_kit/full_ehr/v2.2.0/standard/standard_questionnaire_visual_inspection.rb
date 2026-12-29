require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'
require_relative '../interaction/visual_inspection'

module DaVinciDTRTestKit
  # Shared logic for the visual inspection tests in the Standard Questionnaire group. Each test is
  # flagged with `flag_as_visual_inspection`, declares the `inspect_true_url` and `inspect_false_url`
  # outputs, and calls `wait_for_visual_inspection` with the steps the tester takes in the form the
  # DTR client displays and what they confirm by inspecting it. The wait itself is VisualInspection's;
  # this module skips it when no Questionnaire was returned.
  module StandardQuestionnaireVisualInspection
    include VisualInspection
    include QuestionnaireHelper

    def wait_for_visual_inspection(instructions:, confirm:)
      # Only ask for the inspection if a Questionnaire was actually returned for the tester to inspect
      tags = [QUESTIONNAIRE_PACKAGE_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      skip_if no_questionnaires_returned?(load_tagged_requests(*tags)),
              'No Questionnaire Package requests returned a Questionnaire.'

      super
    end
  end
end
