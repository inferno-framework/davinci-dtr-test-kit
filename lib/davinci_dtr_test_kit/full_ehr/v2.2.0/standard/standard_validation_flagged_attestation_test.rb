require_relative 'standard_questionnaire_attestation'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardValidationFlaggedAttestationTest < Inferno::Test
    include StandardQuestionnaireAttestation

    id :dtr_full_ehr_v220_standard_validation_flagged_attestation
    title 'Client flagged answers that did not meet validation rules'
    description %(
      The DTR client must validate the QuestionnaireResponse on an ongoing basis as the user enters
      data and must visually flag any items that need adjustment to meet validation rules. Inferno's
      Standard Questionnaire has required items that the tester was instructed to leave empty for a
      time. Inferno cannot see how the form was displayed, so the tester attests that those items
      were flagged.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-142',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-143'

    output :attest_true_url
    output :attest_false_url

    run do
      wait_for_attestation(<<~STATEMENT)
        I attest that while Inferno's Standard Questionnaire was being filled out during the previous
        interaction, the DTR client checked the answers as they were entered and visually flagged the
        required items that had no answer, including:
        - **Last Name (pre-populated)** after it was cleared.
        - **Comment (required when enabled)** after it was enabled and before it was filled in.
      STATEMENT
    end
  end
end
