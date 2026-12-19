require_relative 'standard_questionnaire_visual_inspection'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardInspectCompletionTest < Inferno::Test
    include StandardQuestionnaireVisualInspection

    id :dtr_full_ehr_v220_standard_inspect_completion
    title 'Comment is validated and the user chooses to mark the form complete'
    description %(
      The DTR client must validate the QuestionnaireResponse as the user enters data, visually flag
      answers that need adjustment, and for standard Questionnaires, let the user choose to mark the
      QuestionnaireResponse complete once it is valid without marking it complete automatically. In
      Inferno's Standard Questionnaire, **Comment (required when enabled, at least 5 characters)** is
      required once enabled and has a minimum length of 5 characters. Inferno does not see
      QuestionnaireResponses for standard Questionnaires, so the tester completes the form and inspects
      how the DTR client validated it and let them mark it complete.
    )
    flag_as_visual_inspection
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-16',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-142',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-143',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-144',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-145'

    output :inspect_true_url
    output :inspect_false_url

    run do
      wait_for_visual_inspection(
        instructions: <<~INSTRUCTIONS,
          In the Standard Questionnaire form, with **Add a Comment?** answered yes:
          1. Leave **Comment (required when enabled, at least 5 characters)** empty and try to mark the
             form as complete.
          2. Type a comment shorter than 5 characters and try again.
          3. Change the comment to at least 5 characters, then mark the form as complete and save it to
             the EHR.
        INSTRUCTIONS
        confirm: <<~CONFIRM
          - The comment question is flagged as required while it is empty, and flagged again while it
            has fewer than 5 characters.
          - The form cannot be marked as complete until the comment has at least 5 characters.
          - Once all answers are valid, the DTR client gives the user the choice to mark the form as
            complete, and does not mark it as complete automatically.
        CONFIRM
      )
    end
  end
end
