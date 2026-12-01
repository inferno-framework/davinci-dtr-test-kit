require 'securerandom'
require_relative '../../../urls'
require_relative '../../../tags'
require_relative '../../../cross_suite/v2.2.0/questionnaire_helper'

module DaVinciDTRTestKit
  # Shared logic for the true/false attestations in the Standard Questionnaire group. Each test
  # declares the `attest_true_url` and `attest_false_url` outputs and calls `wait_for_attestation`
  # with the statement the tester attests to.
  module StandardQuestionnaireAttestation
    include URLs
    include QuestionnaireHelper

    def wait_for_attestation(statement)
      # Only ask for the attestation if a Questionnaire was actually returned for the tester to complete
      tags = [QUESTIONNAIRE_PACKAGE_TAG]
      tags << config.options[:dtr_workflow_tag] if config.options[:dtr_workflow_tag].present?
      skip_if no_questionnaires_returned?(load_tagged_requests(*tags)),
              'No Questionnaire Package requests returned a Questionnaire.'

      identifier = SecureRandom.hex(32)
      attest_true_url = "#{resume_pass_url}?token=#{identifier}"
      attest_false_url = "#{resume_fail_url}?token=#{identifier}"
      output(attest_true_url:)
      output(attest_false_url:)

      wait(
        identifier:,
        message: <<~MESSAGE
          #{statement}

          [Click here](#{attest_true_url}) if the above statement is **true**.

          [Click here](#{attest_false_url}) if the above statement is **false**.
        MESSAGE
      )
    end
  end
end
