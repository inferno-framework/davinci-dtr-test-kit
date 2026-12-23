require_relative 'standard_questionnaire_visual_inspection'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardInspectEnableWhenTest < Inferno::Test
    include StandardQuestionnaireVisualInspection

    id :dtr_full_ehr_v220_standard_inspect_enable_when
    title 'Comment question is shown and hidden by the Add a Comment? answer'
    description %(
      The DTR client must re-run the Questionnaire's logic as the user changes answers, including
      enabling and disabling items. In Inferno's Standard Questionnaire,
      **Comment (required when enabled, at least 5 characters)** is only enabled when
      **Add a Comment?** is answered yes. Inferno cannot see the form the DTR client displays, so the
      tester toggles the answer and inspects whether the comment question is shown and hidden.
    )
    flag_as_visual_inspection
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-150'

    output :inspect_true_url
    output :inspect_false_url

    run do
      wait_for_visual_inspection(
        instructions: <<~INSTRUCTIONS,
          In the Standard Questionnaire form, answer **Add a Comment?** with yes, then no, then yes again.
        INSTRUCTIONS
        confirm: <<~CONFIRM
          - **Comment (required when enabled, at least 5 characters)** is displayed while
            **Add a Comment?** is answered yes.
          - The comment question is hidden while **Add a Comment?** is answered no.
        CONFIRM
      )
    end
  end
end
