require 'securerandom'
require_relative '../../../urls'
require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  # Shared logic for the visual inspection tests in the Standard Questionnaire group. Each test is
  # flagged with `flag_as_visual_inspection`, declares the `inspect_true_url` and `inspect_false_url`
  # outputs, and calls `wait_for_visual_inspection` with the steps the tester takes in the form the
  # DTR client displays and what they confirm by inspecting it.
  module StandardQuestionnaireVisualInspection
    include URLs
    include QuestionnaireHelper

    def wait_for_visual_inspection(instructions:, confirm:)
      # Only ask for the inspection if a Questionnaire was actually returned for the tester to inspect
      tags = [QUESTIONNAIRE_PACKAGE_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      skip_if no_questionnaires_returned?(load_tagged_requests(*tags)),
              'No Questionnaire Package requests returned a Questionnaire.'

      identifier = SecureRandom.hex(32)
      inspect_true_url = "#{resume_pass_url}?token=#{identifier}"
      inspect_false_url = "#{resume_fail_url}?token=#{identifier}"
      output(inspect_true_url:)
      output(inspect_false_url:)

      wait(
        identifier:,
        timeout: 600,
        message: <<~MESSAGE
          **Visual Inspection**:

          #{instructions.strip}

          Inspect the DTR client and confirm that:
          #{confirm.strip}

          [Click here](#{inspect_true_url}) if the DTR client behaves as expected.

          [Click here](#{inspect_false_url}) if the DTR client does **not** behave as expected.
        MESSAGE
      )
    end
  end
end
