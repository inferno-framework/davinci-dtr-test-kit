require_relative 'standard_questionnaire_visual_inspection'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardInspectPopulationTest < Inferno::Test
    include StandardQuestionnaireVisualInspection

    id :dtr_full_ehr_v220_standard_inspect_population
    title 'Last name is pre-populated and first name candidates are offered'
    description %(
      Before showing a Questionnaire to the user, the DTR client must attempt to populate the enabled
      items that have an
      [initialExpression](http://hl7.org/fhir/uv/sdc/STU3/StructureDefinition-sdc-questionnaire-initialExpression.html)
      or a
      [candidateExpression](http://hl7.org/fhir/uv/sdc/STU3/StructureDefinition-sdc-questionnaire-candidateExpression.html).
      Inferno cannot see the form the DTR client displays, so the tester inspects it and confirms that
      the last name was pre-populated and the patient's given names are offered as first name candidates.
    )
    flag_as_visual_inspection
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-62'

    output :inspect_true_url
    output :inspect_false_url

    run do
      wait_for_visual_inspection(
        instructions: <<~INSTRUCTIONS,
          Look at the Standard Questionnaire form the DTR client displays, before entering or changing
          any answers.
        INSTRUCTIONS
        confirm: <<~CONFIRM
          - **Last Name (pre-populated)** shows the patient's last name.
          - **First Name (choose from candidates)** offers the patient's given names as candidates to
            choose from.
        CONFIRM
      )
    end
  end
end
