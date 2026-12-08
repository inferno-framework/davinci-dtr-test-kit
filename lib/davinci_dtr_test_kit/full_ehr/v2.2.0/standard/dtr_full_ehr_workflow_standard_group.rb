require_relative '../dtr_full_ehr_abstract_standard_group'
require_relative 'standard_expression_population_attestation_test'
require_relative 'standard_validation_flagged_attestation_test'
require_relative 'standard_form_updates_attestation_test'
require_relative 'standard_user_marks_complete_attestation_test'

module DaVinciDTRTestKit
  class DTRFullEHRV220WorkflowStandard < DTRFullEHRV220AbstractStandard
    title 'Standard Questionnaire'
    id :dtr_full_ehr_v220_workflow_standard
    description <<~DESCRIPTION
      During this group, the DTR client will complete Inferno's Standard Questionnaire, a short
      standard (not adaptive) Questionnaire, and demonstrate that it:
      - pre-populates answers, offers candidate answers, and calculates answers using the
        `initialExpression`, `candidateExpression`, and `calculatedExpression` extensions before the
        form is shown to the user,
      - validates answers as the user fills out the form and flags answers that need adjustment,
      - re-evaluates calculations, enabled items, and validation as the user changes answers, and
      - lets the user mark the form as complete, without marking it complete automatically.

      Inferno returns a Questionnaire with five questions, each labeled with what it demonstrates:
      - **Last Name (pre-populated)**: required, pre-populated with the patient's last name.
      - **First Name (choose from candidates)**: required, offers the patient's given names as candidates.
      - **Full Name (calculated)**: read-only, calculated from the first and last name answers.
      - **Add a Comment?**: enables the next question when answered yes.
      - **Comment (required when enabled)**: required, but only once it is enabled.

      Completing the Questionnaire in the way needed by this test requires that:
      1. The DTR client supports evaluation of FHIRPath expressions within the `initialExpression`,
         `candidateExpression`, and `calculatedExpression` extensions, with the Patient resource
         available in the `%patient` context variable as directed by the
         [`launchContext` extension](https://hl7.org/fhir/uv/sdc/STU4/en/StructureDefinition-sdc-questionnaire-launchContext.html)
         in Inferno's Questionnaire for this test.
      2. The tester launches DTR in the context of a patient with a recorded first (given) and last name.
    DESCRIPTION
    run_as_group

    config(
      options: {
        qp_single_use: true,
        dtr_workflow_tag: 'static',
        qp_response_template_fixture: File.join('standard', 'parameters_questionnaire_standard.json'),
        interaction_attestation: {
          instructions: <<~INSTRUCTIONS,
            Inferno will wait while the tester uses the DTR client to complete Inferno's Standard
            Questionnaire, retrieved from Inferno's simulated payer server. Launch DTR for a Patient
            that has a recorded first and last name, and complete the Questionnaire as follows:
            1. When the form loads, before changing anything, review **Last Name (pre-populated)**,
               the candidates offered for **First Name (choose from candidates)**, and
               **Full Name (calculated)**.
            2. **First Name (choose from candidates)**: choose one of the candidates.
            3. **Last Name (pre-populated)**: change it to a different value, then clear it so that
               it is empty, then enter a last name again.
            4. **Add a Comment?**: answer yes, then fill in **Comment (required when enabled)**.
            5. Mark the form as complete and save it to the EHR.
          INSTRUCTIONS
          statement: "Inferno's Standard Questionnaire was completed and saved to the EHR following " \
                     'the steps described above.'
        }
      }
    )

    interaction_group = groups.first
    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_standard_interaction_wait
      title 'Retrieve and complete the Standard Questionnaire'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR, retrieves Inferno's
        Standard Questionnaire, and completes it following the instructions provided. To continue,
        the tester attests whether the Questionnaire was completed as instructed. Attesting false
        fails this test, and the remaining tests are still evaluated.
      )
      verifies_requirements 'hl7.fhir.us.davinci-dtr_2.2.0@spec-16'
    end

    group do
      id :dtr_full_ehr_v220_standard_behavior
      title 'Standard Questionnaire Behavior'

      test from: :dtr_full_ehr_v220_standard_expression_population_attestation
      test from: :dtr_full_ehr_v220_standard_validation_flagged_attestation
      test from: :dtr_full_ehr_v220_standard_form_updates_attestation
      test from: :dtr_full_ehr_v220_standard_user_marks_complete_attestation
    end
  end
end
