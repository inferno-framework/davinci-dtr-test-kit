require 'securerandom'
require_relative '../../../urls'
require_relative 'expired_questionnaire_helper'

module DaVinciDTRTestKit
  class DTRFullEHRV220ExpiredQuestionnaireAttestationTest < Inferno::Test
    include URLs
    include ExpiredQuestionnaireHelper

    id :dtr_full_ehr_v220_expired_questionnaire_attestation
    title 'Client stops the expired QuestionnaireResponse and notifies the user'
    description %(
      The DTR IG [requires](https://hl7.org/fhir/us/davinci-dtr/2.2.0/en/specification.html#ci-c-spec-123)
      that when a retrieved Questionnaire has an `effectivePeriod` that has ended, the DTR client
      change the status of any work-in-progress QuestionnaireResponses for it to `stopped` and notify
      the user that the previously recorded content has expired. Inferno cannot see the saved
      QuestionnaireResponse or what the client showed the user, so the tester attests to both here.
      The test is skipped if Inferno never returned the Questionnaire as expired.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-123'

    output :attest_true_url
    output :attest_false_url

    run do
      skip_if expiring_packages.blank?, no_expired_questionnaire_message

      identifier = SecureRandom.hex(32)
      attest_true_url = "#{resume_pass_url}?token=#{identifier}"
      attest_false_url = "#{resume_fail_url}?token=#{identifier}"
      output(attest_true_url:)
      output(attest_false_url:)

      wait(
        identifier:,
        message: %(
          I attest that when DTR was relaunched from the saved QuestionnaireResponse, the DTR client
          - told the user that the Questionnaire had expired and that the content previously recorded
            for it had expired, and
          - changed the status of the saved QuestionnaireResponse to `stopped`.

          [Click here](#{attest_true_url}) if the above statement is **true**.

          [Click here](#{attest_false_url}) if the above statement is **false**.
        )
      )
    end
  end
end
