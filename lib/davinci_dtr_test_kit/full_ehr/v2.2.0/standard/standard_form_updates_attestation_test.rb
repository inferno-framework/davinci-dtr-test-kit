require_relative 'standard_questionnaire_attestation'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardFormUpdatesAttestationTest < Inferno::Test
    include StandardQuestionnaireAttestation

    id :dtr_full_ehr_v220_standard_form_updates_attestation
    title 'Client updated the form as answers changed'
    description %(
      The DTR client must watch for changes to answers that other parts of the Questionnaire depend
      on and re-run the form logic, updating calculated values, enabled items, and validation as
      the user makes changes. In Inferno's Standard Questionnaire, the tester was instructed to
      change answers that **Full Name (calculated)** and **Comment (required when enabled)** depend
      on. Inferno cannot see how the form was displayed, so the tester attests that the form was
      updated as those changes were made.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-150'

    output :attest_true_url
    output :attest_false_url

    run do
      wait_for_attestation(<<~STATEMENT)
        I attest that as answers in Inferno's Standard Questionnaire were changed during the previous
        interaction, the DTR client updated the form and showed the correct values and flags as each
        change was made:
        - **Full Name (calculated)** was recalculated when a first name was chosen and each time the
          last name was changed.
        - **Comment (required when enabled)** was enabled once **Add a Comment?** was answered yes.
        - The validation flags on **Last Name (pre-populated)** and
          **Comment (required when enabled)** appeared while they were empty and went away once
          they were filled in.
      STATEMENT
    end
  end
end
