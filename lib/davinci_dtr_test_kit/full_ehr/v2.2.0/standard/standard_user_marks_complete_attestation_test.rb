require_relative 'standard_questionnaire_attestation'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardUserMarksCompleteAttestationTest < Inferno::Test
    include StandardQuestionnaireAttestation

    id :dtr_full_ehr_v220_standard_user_marks_complete_attestation
    title 'User chose to mark the form as complete'
    description %(
      For standard Questionnaires, once the QuestionnaireResponse is valid the DTR client must
      indicate that to the user and allow them to mark it as complete, and must not mark it as
      complete automatically. Inferno does not see QuestionnaireResponses for standard
      Questionnaires, so the tester attests to how the form was completed.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-144',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-145'

    output :attest_true_url
    output :attest_false_url

    run do
      wait_for_attestation(<<~STATEMENT)
        I attest that during the previous interaction, once all required answers in Inferno's
        Standard Questionnaire were filled in and valid, the DTR client indicated that the form was
        valid and let the user choose to mark it as complete, and that the DTR client did **not** mark
        the form as complete automatically.
      STATEMENT
    end
  end
end
