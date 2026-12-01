require_relative 'standard_questionnaire_attestation'

module DaVinciDTRTestKit
  class DTRFullEHRV220StandardExpressionPopulationAttestationTest < Inferno::Test
    include StandardQuestionnaireAttestation

    id :dtr_full_ehr_v220_standard_expression_population_attestation
    title 'Client populated answers from expressions before showing the form'
    description %(
      Before showing a Questionnaire to the user, the DTR client must attempt to populate all enabled
      items that have
      [initialExpression](http://hl7.org/fhir/uv/sdc/STU3/StructureDefinition-sdc-questionnaire-initialExpression.html),
      [candidateExpression](http://hl7.org/fhir/uv/sdc/STU3/StructureDefinition-sdc-questionnaire-candidateExpression.html),
      and [calculatedExpression](http://hl7.org/fhir/uv/sdc/STU3/StructureDefinition-sdc-questionnaire-calculatedExpression.html)
      extensions. Inferno's Standard Questionnaire has one item with each. Inferno cannot see how
      the form was displayed, so the tester attests that each was populated when the form loaded.
    )
    verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-62'

    output :attest_true_url
    output :attest_false_url

    run do
      wait_for_attestation(<<~STATEMENT)
        I attest that when Inferno's Standard Questionnaire was first shown during the previous
        interaction, before any answers were entered:
        - **Last Name (pre-populated)** showed the patient's last name, populated using its
          `initialExpression`.
        - **First Name (choose from candidates)** offered the patient's given names as candidates
          to choose from, populated using its `candidateExpression`.
        - **Full Name (calculated)** showed the value calculated using its `calculatedExpression`
          (the pre-populated last name, since no first name had been chosen yet).
      STATEMENT
    end
  end
end
