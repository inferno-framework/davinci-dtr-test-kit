require_relative '../dtr_full_ehr_abstract_standard_group'
require_relative 'standard_inspect_population_test'
require_relative 'standard_inspect_calculation_test'
require_relative 'standard_inspect_enable_when_test'
require_relative 'standard_inspect_completion_test'

module DaVinciDTRTestKit
  class DTRFullEHRV220WorkflowStandard < DTRFullEHRV220AbstractStandard
    title 'Standard Questionnaire'
    id :dtr_full_ehr_v220_workflow_standard
    description <<~DESCRIPTION
      During this group, the DTR client will retrieve and complete Inferno's Standard Questionnaire, a
      short standard (not adaptive) Questionnaire, and the tester will visually inspect that the client:
      - pre-populates the last name using `initialExpression` and offers first name candidates using
        `candidateExpression`,
      - calculates the full name using `calculatedExpression` and updates it as the first name changes,
      - shows and hides the comment question as the answer it depends on changes, and
      - validates the comment as the user fills out the form, and lets the user mark the form as
        complete, without marking it complete automatically.

      Inferno returns a Questionnaire with five questions, each labeled with what it demonstrates:
      - **Last Name (pre-populated)**: required, pre-populated with the patient's last name.
      - **First Name (choose from candidates)**: required, offers the patient's given names as candidates.
      - **Full Name (calculated)**: read-only, calculated from the first and last name answers.
      - **Add a Comment?**: enables the next question when answered yes.
      - **Comment (required when enabled, at least 5 characters)**: required once it is enabled, with a
        minimum length of 5 characters.

      Inferno continues as soon as the DTR client requests the Questionnaire. The tester then keeps the
      form open and follows the steps in each visual inspection test. If no Questionnaire was returned,
      the visual inspection tests skip.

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
        continue_after_questionnaire_package: true,
        interaction_message: <<~MESSAGE
          Inferno will wait while the tester uses the DTR client to retrieve Inferno's Standard
          Questionnaire from Inferno's simulated payer server. Launch DTR for a Patient that has a
          recorded first and last name.

          Inferno continues automatically once the DTR client requests the Questionnaire. Keep the form
          open: the following tests ask you to fill it out step by step and inspect how the DTR client
          behaves.

          If the DTR client can't request the Questionnaire, [click here](%<continuation_url>s) to
          continue without it. The tests that follow will then skip.
        MESSAGE
      }
    )

    interaction_group = groups.first

    # The visual inspection tests below cover how the client displayed and handled this Questionnaire,
    # so the general rendering attestation isn't needed.
    interaction_group.remove :dtr_full_ehr_v220_ui_display_and_interaction
    interaction_group.replace :dtr_full_ehr_v220_interaction_wait, :dtr_full_ehr_v220_interaction_wait do
      id :dtr_full_ehr_v220_standard_interaction_wait
      title 'Retrieve the Standard Questionnaire'
      description %(
        Inferno will act as a Payer DTR Server while the tester launches DTR and the client requests
        Inferno's Standard Questionnaire. The test passes, and the group continues to the visual
        inspection tests, as soon as Inferno receives a `$questionnaire-package` request.
      )
    end
    interaction_group.test from: :dtr_full_ehr_v220_standard_inspect_population
    interaction_group.test from: :dtr_full_ehr_v220_standard_inspect_calculation
    interaction_group.test from: :dtr_full_ehr_v220_standard_inspect_enable_when
    interaction_group.test from: :dtr_full_ehr_v220_standard_inspect_completion
  end
end
