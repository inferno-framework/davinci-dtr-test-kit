require_relative 'standard_questionnaire_visual_inspection'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardInspectCalculationTest < Inferno::Test
    include StandardQuestionnaireVisualInspection

    id :dtr_full_ehr_v220_standard_inspect_calculation
    title 'Full name is calculated as the first name is chosen and typed in'
    description %(
      The DTR client must populate items that have a
      [calculatedExpression](http://hl7.org/fhir/uv/sdc/STU3/StructureDefinition-sdc-questionnaire-calculatedExpression.html),
      and re-run that logic when the answers it depends on change. In Inferno's Standard Questionnaire,
      **Full Name (calculated)** is calculated from the first and last name answers. Inferno cannot see
      the form the DTR client displays, so the tester changes the first name and inspects the full name.
    )
    flag_as_visual_inspection
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-62',
                          'hl7.fhir.us.davinci-dtr_2.2.0@spec-150'

    output :inspect_true_url
    output :inspect_false_url

    run do
      wait_for_visual_inspection(
        instructions: <<~INSTRUCTIONS,
          In the Standard Questionnaire form:
          1. **First Name (choose from candidates)**: choose one of the candidates.
          2. **First Name (choose from candidates)**: replace the answer by typing in a different first name.
        INSTRUCTIONS
        confirm: <<~CONFIRM
          - After a candidate is chosen, **Full Name (calculated)** shows that first name followed by the
            last name.
          - After a different first name is typed in, **Full Name (calculated)** updates to show the typed
            first name followed by the last name.
        CONFIRM
      )
    end
  end
end
